#include "ops.h"
#include "watchdog.h"
#include "entry.h"
#include "tags.h"
#include "trash.h"
#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QMimeData>
#include <QProcess>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QThreadPool>
#include <QTimer>
#include <QUrl>
#include <dirent.h>
#include <fcntl.h>
#include <linux/fs.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/xattr.h>
#include <unistd.h>

static QByteArray enc(const QString& s) { return QFile::encodeName(s); }
static QString    base(const QString& p) { return p.section('/', -1); }
static QString    dirOf(const QString& p) { const QString d = p.section('/', 0, -2); return d.isEmpty() ? "/" : d; }
static QString    join(const QString& d, const QString& n) { return d == "/" ? "/" + n : d + "/" + n; }
static QString    why() { return QString::fromLocal8Bit(strerror(errno)); }
static bool       exists(const QString& p) { struct stat s; return lstat(enc(p).constData(), &s) == 0; }
static bool       isDir(const QString& p) { struct stat s; return lstat(enc(p).constData(), &s) == 0 && S_ISDIR(s.st_mode); }
// rename that never overwrites
static bool rename0(const QString& a, const QString& b) {
    if (renameat2(AT_FDCWD, enc(a).constData(), AT_FDCWD, enc(b).constData(), RENAME_NOREPLACE) == 0) return true;
    if (errno != EINVAL && errno != ENOSYS) return false;
    if (exists(b)) { errno = EEXIST; return false; }
    return ::rename(enc(a).constData(), enc(b).constData()) == 0;
}
QString uniqueName(const QString& dir, const QString& name, const QString& word) {
    if (word.isEmpty() && !exists(join(dir, name))) return name;
    const QString e = isDir(join(dir, name)) ? QString() : ext(name);
    QString       stem = name.left(name.size() - e.size());
    const QString w = word.isEmpty() ? QString() : " " + word;
    stem.remove(QRegularExpression(word.isEmpty() ? QString(" \\d+$") : QString(" %1( \\d+)?$").arg(word)));
    for (int i = 1;; i++) {
        const QString n = stem + w + (i == 1 && !w.isEmpty() ? QString() : " " + QString::number(i + (w.isEmpty() ? 1 : 0))) + name.right(e.size());
        if (!exists(join(dir, n))) return n;
    }
}

// ── Job ──
void Job::pause() { hold = true; set("paused"); }
void Job::resume() { { QMutexLocker l(&m); hold = false; } cond.wakeAll(); set("running"); }
void Job::cancel() { { QMutexLocker l(&m); stop = true; hold = false; if (m_answer.isEmpty()) m_answer = "cancel"; } cond.wakeAll(); }
bool Job::checkpoint() {
    if (hold) { QMutexLocker l(&m); while (hold && !stop) cond.wait(&m); }
    return !stop;
}
QString Job::ask(const QString& src, const QString& dst, bool dirs) {
    QMutexLocker l(&m);
    const QString& always = dirs ? m_forDirs : m_forFiles;
    if (!always.isEmpty()) return always;
    struct stat a{}, b{};
    lstat(enc(src).constData(), &a);
    lstat(enc(dst).constData(), &b);
    m_conflict = {{"name", base(dst)}, {"src", src}, {"dst", dst}, {"dirs", dirs}, {"dir", dirOf(dst)}, {"srcSize", double(a.st_size)}, {"dstSize", double(b.st_size)},
        {"srcTime", QDateTime::fromSecsSinceEpoch(a.st_mtime)}, {"dstTime", QDateTime::fromSecsSinceEpoch(b.st_mtime)}};
    m_answer.clear();
    m_state = "conflict";
    l.unlock();
    emit tick();
    emit conflictChanged();
    l.relock();
    while (m_answer.isEmpty() && !stop) cond.wait(&m);
    const QString r = stop ? "cancel" : m_answer;
    m_state = "running";
    m_conflict.clear();
    l.unlock();
    emit tick();
    emit conflictChanged();
    return r;
}
void Job::resolve(const QString& a, bool all) {
    {
        QMutexLocker l(&m);
        if (all && a != "cancel") { if (m_conflict["dirs"].toBool()) m_forDirs = a; else m_forFiles = a; }
        m_answer = a;
        if (a == "cancel") stop = true;
    }
    cond.wakeAll();
}
void Job::sample() {
    const qint64 now = QDateTime::currentMSecsSinceEpoch(), b = bytes;
    if (m_lastT && now > m_lastT && !hold) { const double v = (b - m_last) * 1000.0 / (now - m_lastT); m_speed = m_speed > 0 ? m_speed * 0.7 + v * 0.3 : v; }
    m_last = b;
    m_lastT = now;
    emit tick();
}

// ── Ops ──
Ops::Ops(QObject* p) : QObject(p) {
    connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, [this] {
        const auto* d = QGuiApplication::clipboard()->mimeData();
        m_cut.clear();
        if (d && d->data("application/x-kde-cutselection").startsWith('1')) for (const auto& u : d->urls()) m_cut << u.toLocalFile();
        emit clipboardChanged();
    });
}
QVariantList Ops::jobs() const { QVariantList l; for (auto* j : m_jobs) l << QVariant::fromValue(j); return l; }
void Ops::push(const Record& r) {
    if (r.steps.isEmpty()) return;
    m_undo << r;
    if (m_undo.size() > 100) m_undo.removeFirst();
    m_redo.clear();
    emit historyChanged();
}
template <class F> Job* Ops::start(const QString& title, const QString& icon, F&& work) {
    static QThreadPool pool;
    pool.setMaxThreadCount(4);
    auto* j = new Job;
    j->setParent(this);
    j->title = title;
    j->icon = icon;
    m_jobs << j;
    emit jobsChanged();
    auto* t = new QTimer(j);
    connect(t, &QTimer::timeout, j, &Job::sample);
    t->start(200);
    Watchdog::jobs++;
    pool.start([this, j, t, work = std::forward<F>(work)] {
        struct Leave { ~Leave() { Watchdog::jobs--; } } leave;
        work(j);
        QMetaObject::invokeMethod(this, [this, j, t] {
            t->stop();
            const auto errs = j->errors();
            const bool ok = errs.isEmpty() && !j->stop;
            j->set(j->stop ? "cancelled" : ok ? "done" : "failed");
            push(j->rec);                                            // a cancelled copy can be undone as well
            if (!j->results.isEmpty()) emit created(j->results);
            if (!errs.isEmpty()) emit failed(errs.size() == 1 ? errs.first() : QString("%1 (and %2 more problems)").arg(errs.first()).arg(errs.size() - 1));
            emit j->finished(ok, j->results);
            QTimer::singleShot(ok || j->stop ? 900 : 8000, j, [this, j] { dismiss(j); });
        }, Qt::QueuedConnection);
    });
    return j;
}
void Ops::dismiss(Job* j) { if (j && m_jobs.removeOne(j)) { emit jobsChanged(); j->deleteLater(); } }

// ── copying ──
static void scan(Job* j, const QByteArray& p, std::atomic<qint64>& total, const std::atomic<bool>& stop) {
    struct stat s;
    if (stop || lstat(p.constData(), &s) != 0) return;
    if (S_ISREG(s.st_mode)) total += s.st_size;
    if (!S_ISDIR(s.st_mode)) return;
    DIR* d = opendir(p.constData());
    if (!d) return;
    while (dirent* e = readdir(d)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) scan(j, p + "/" + e->d_name, total, stop);
    closedir(d);
}
static void copyAttrs(int in, int out, const struct stat& s) {
    char names[4096], val[65536];
    const ssize_t n = flistxattr(in, names, sizeof names);
    for (ssize_t i = 0; i < n; i += strlen(names + i) + 1) {
        if (strncmp(names + i, "user.", 5)) continue;
        const ssize_t k = fgetxattr(in, names + i, val, sizeof val);
        if (k >= 0) fsetxattr(out, names + i, val, k, 0);
    }
    fchmod(out, s.st_mode & 07777);
    const timespec t[2] = {s.st_atim, s.st_mtim};
    futimens(out, t);
}
bool Ops::copyFile(Job* j, const QByteArray& src, const QByteArray& dst, const struct stat& s) {
    const int in = open(src.constData(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
    if (in < 0) { j->fail(QString("Couldn’t read “%1”: %2").arg(base(QFile::decodeName(src)), why())); return false; }
    // written under a hidden temporary name, so a half-copied file never looks finished
    const QByteArray part = dst.left(dst.lastIndexOf('/') + 1) + ".cove-" + QByteArray::number(quint64(QDateTime::currentMSecsSinceEpoch()) ^ quintptr(&s), 36) + ".part";
    const int out = open(part.constData(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
    if (out < 0) { j->fail(QString("Couldn’t write to “%1”: %2").arg(base(dirOf(QFile::decodeName(dst))), why())); close(in); return false; }
    bool ok = true;
    if (ioctl(out, FICLONE, in) == 0) j->bytes += s.st_size;          // btrfs/xfs: instant, shares the data
    else {
        posix_fadvise(in, 0, 0, POSIX_FADV_SEQUENTIAL);
        qint64 left = s.st_size;
        bool   plain = s.st_size == 0;                                // /proc-like files report no size
        while (ok && left > 0 && !plain) {
            if (!j->checkpoint()) { ok = false; break; }
            const ssize_t n = copy_file_range(in, nullptr, out, nullptr, qMin<qint64>(left, 16 << 20), 0);
            if (n > 0) { left -= n; j->bytes += n; }
            else if (n == 0) break;
            else if (errno == EINTR) continue;
            else if (errno == EXDEV || errno == EINVAL || errno == EOPNOTSUPP || errno == ENOSYS || errno == EPERM) plain = true;
            else { j->fail(QString("Couldn’t copy “%1”: %2").arg(base(QFile::decodeName(src)), why())); ok = false; }
        }
        if (ok && plain) {
            static thread_local std::vector<char> buf(4 << 20);
            for (;;) {
                if (!j->checkpoint()) { ok = false; break; }
                const ssize_t n = read(in, buf.data(), buf.size());
                if (n == 0) break;
                if (n < 0) { if (errno == EINTR) continue; j->fail(QString("Couldn’t read “%1”: %2").arg(base(QFile::decodeName(src)), why())); ok = false; break; }
                for (ssize_t w = 0; w < n && ok;) { const ssize_t k = write(out, buf.data() + w, n - w); if (k < 0) { if (errno == EINTR) continue; j->fail(QString("Couldn’t copy “%1”: %2").arg(base(QFile::decodeName(src)), why())); ok = false; } else w += k; }
                j->bytes += n;
            }
        }
    }
    if (ok) copyAttrs(in, out, s);
    close(in);
    if (close(out) != 0 && ok) { j->fail(QString("Couldn’t finish “%1”: %2").arg(base(QFile::decodeName(src)), why())); ok = false; }
    if (ok && !rename0(QFile::decodeName(part), QFile::decodeName(dst))) { j->fail(QString("Couldn’t save “%1”: %2").arg(base(QFile::decodeName(dst)), why())); ok = false; }
    if (!ok) unlink(part.constData());
    return ok;
}
// copies src to dst, which doesn't exist yet. true = everything arrived
bool Ops::copyTree(Job* j, const QString& src, const QString& dst) {
    if (!j->checkpoint()) return false;
    const QByteArray a = enc(src), b = enc(dst);
    struct stat s;
    if (lstat(a.constData(), &s) != 0) { j->fail(QString("“%1” is gone").arg(base(src))); return false; }
    j->say(base(src));
    if (S_ISLNK(s.st_mode)) {
        QByteArray t(4096, 0);
        const ssize_t n = readlink(a.constData(), t.data(), t.size() - 1);
        if (n < 0 || symlink(t.left(n).constData(), b.constData()) != 0) { j->fail(QString("Couldn’t copy the link “%1”: %2").arg(base(src), why())); return false; }
        return true;
    }
    if (S_ISREG(s.st_mode)) return copyFile(j, a, b, s);
    if (!S_ISDIR(s.st_mode)) { j->fail(QString("“%1” isn’t a normal file, so it was skipped").arg(base(src))); return false; }
    if (mkdir(b.constData(), 0700) != 0) { j->fail(QString("Couldn’t create “%1”: %2").arg(base(dst), why())); return false; }
    bool ok = true;
    if (DIR* d = opendir(a.constData())) {
        QVector<QByteArray> names;
        while (dirent* e = readdir(d)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) names << e->d_name;
        closedir(d);
        for (const auto& n : names) { const QString q = QFile::decodeName(n); ok = copyTree(j, join(src, q), join(dst, q)) && ok; if (j->stop) { ok = false; break; } }
    } else { j->fail(QString("Couldn’t open “%1”: %2").arg(base(src), why())); ok = false; }
    const int in = open(a.constData(), O_RDONLY | O_DIRECTORY | O_CLOEXEC), out = open(b.constData(), O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (in >= 0 && out >= 0) copyAttrs(in, out, s);
    if (in >= 0) close(in);
    if (out >= 0) close(out);
    return ok;
}
void Ops::removeTree(Job* j, const QString& path) {
    if (j && !j->checkpoint()) return;
    const QByteArray p = enc(path);
    struct stat s;
    if (lstat(p.constData(), &s) != 0) return;
    if (j) j->say(base(path));
    if (S_ISDIR(s.st_mode)) {
        if ((s.st_mode & 0700) != 0700) chmod(p.constData(), (s.st_mode & 07777) | 0700);
        if (DIR* d = opendir(p.constData())) {
            QVector<QByteArray> names;
            while (dirent* e = readdir(d)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) names << e->d_name;
            closedir(d);
            for (const auto& n : names) removeTree(j, join(path, QFile::decodeName(n)));
        }
        if (j && j->stop) return;
        if (rmdir(p.constData()) != 0 && j) j->fail(QString("Couldn’t delete “%1”: %2").arg(base(path), why()));
    } else {
        if (unlink(p.constData()) != 0) { if (j) j->fail(QString("Couldn’t delete “%1”: %2").arg(base(path), why())); }
        else if (j) j->bytes += s.st_size;
    }
}
void Ops::transfer(Job* j, const QString& src, const QString& dir, bool move) {
    if (!j->checkpoint()) return;
    const QString name = base(src);
    QString       dst = join(dir, name);
    if (!exists(src)) { j->fail(QString("“%1” is gone").arg(name)); return; }
    const bool srcDir = isDir(src);
    const QString rs = QFileInfo(src).canonicalFilePath(), rd = QFileInfo(dir).canonicalFilePath();
    if (srcDir && (rd == rs || rd.startsWith(rs + "/"))) { j->fail(QString("“%1” can’t be %2 into itself").arg(name, move ? "moved" : "copied")); return; }
    if (move && rd == QFileInfo(dirOf(src)).canonicalFilePath()) return;                          // already there
    if (dst == src) { dst = join(dir, uniqueName(dir, name, "copy")); }
    else if (exists(dst)) {
        const bool    both = srcDir && isDir(dst);
        const QString a = j->ask(src, dst, both);
        if (a == "cancel") { j->stop = true; return; }
        if (a == "skip") { struct stat s; if (!srcDir && lstat(enc(src).constData(), &s) == 0) j->bytes += s.st_size; return; }
        if (a == "merge" && both) {
            QDir d(src);
            const auto names = d.entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
            for (const auto& n : names) transfer(j, join(src, n), dst, move);
            if (move && !j->stop) rmdir(enc(src).constData());                                   // only goes if everything moved
            j->results << dst;
            return;
        }
        if (a == "replace") {
            QString err;
            const QString t = toTrash(dst, &err);                                                // the old one stays recoverable
            if (t.isEmpty()) { j->fail(QString("Couldn’t replace “%1”: %2").arg(name, err)); return; }
            j->rec.steps << Step{Step::Trash, dst, t};
        } else dst = join(dir, uniqueName(dir, name));
    }
    if (move) {
        struct stat s;
        const qint64 sz = lstat(enc(src).constData(), &s) == 0 && S_ISREG(s.st_mode) ? s.st_size : 0;
        j->say(name);
        if (rename0(src, dst)) { j->bytes += sz; j->rec.steps << Step{Step::Move, src, dst}; j->results << dst; TagIndex::get()->moved(src, dst); return; }
        if (errno != EXDEV) { j->fail(QString("Couldn’t move “%1”: %2").arg(name, why())); return; }
    }
    if (copyTree(j, src, dst)) {
        if (move) {                                                                              // other drive: the original goes only after a full copy
            removeTree(nullptr, src);
            j->rec.steps << Step{Step::Move, src, dst};
            TagIndex::get()->moved(src, dst);
        } else j->rec.steps << Step{Step::Restore, QString(), dst};
        j->results << dst;
    } else if (exists(dst)) {
        if (j->stop) removeTree(nullptr, dst);                                                   // cancelled: no half copies left behind
        else { j->rec.steps << Step{Step::Restore, QString(), dst}; j->results << dst; }
    }
}
static QString many(const QStringList& s, const QString& verb) { return s.size() == 1 ? verb + " “" + base(s.first()) + "”" : verb + QString(" %1 items").arg(s.size()); }
Job* Ops::copy(const QStringList& src, const QString& dir) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Copying"), "content_copy", [src, dir](Job* j) {
        j->rec.label = many(src, "Copy");
        for (const auto& s : src) scan(j, enc(s), j->total, j->stop);
        for (const auto& s : src) transfer(j, s, dir, false);
    });
}
Job* Ops::move(const QStringList& src, const QString& dir) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Moving"), "drive_file_move", [src, dir](Job* j) {
        j->rec.label = many(src, "Move");
        struct stat a{}, b{};
        stat(enc(dir).constData(), &b);
        for (const auto& s : src) if (lstat(enc(s).constData(), &a) == 0 && a.st_dev != b.st_dev) scan(j, enc(s), j->total, j->stop);
        for (const auto& s : src) transfer(j, s, dir, true);
    });
}
Job* Ops::duplicate(const QStringList& src) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Duplicating"), "content_copy", [src](Job* j) {
        j->rec.label = many(src, "Duplicate");
        for (const auto& s : src) scan(j, enc(s), j->total, j->stop);
        for (const auto& s : src) transfer(j, s, dirOf(s), false);
    });
}
// ── trash ──
QString Ops::toTrash(const QString& path, QString* err) {
    struct stat s, h;
    if (lstat(enc(path).constData(), &s) != 0) { *err = why(); return {}; }
    QString root = Trash::home();
    QDir().mkpath(root + "/files");
    QDir().mkpath(root + "/info");
    QString stored = path;
    if (stat(enc(root).constData(), &h) != 0 || h.st_dev != s.st_dev) {                          // other drive: its own .Trash-UID
        QString top = dirOf(path), up;
        struct stat t;
        while (top != "/" && (up = dirOf(top), stat(enc(up).constData(), &t) == 0) && t.st_dev == s.st_dev) top = up;
        root = join(top, ".Trash-" + QString::number(getuid()));
        mkdir(enc(root).constData(), 0700);
        mkdir(enc(root + "/files").constData(), 0700);
        mkdir(enc(root + "/info").constData(), 0700);
        stored = path.mid(top == "/" ? 1 : top.size() + 1);
    }
    const QString n = base(path), e = isDir(path) ? QString() : ext(n), stem = n.left(n.size() - e.size());
    for (int i = 1; i < 10000; i++) {
        const QString t = i == 1 ? n : stem + "." + QString::number(i) + n.right(e.size());
        const QByteArray info = enc(root + "/info/" + t + ".trashinfo");
        const int fd = open(info.constData(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
        if (fd < 0) { if (errno == EEXIST) continue; *err = why(); return {}; }
        const QByteArray body = "[Trash Info]\nPath=" + QUrl::toPercentEncoding(stored, "/") + "\nDeletionDate=" + QDateTime::currentDateTime().toString("yyyy-MM-ddTHH:mm:ss").toLatin1() + "\n";
        const bool w = write(fd, body.constData(), body.size()) == body.size();
        close(fd);
        const QString to = root + "/files/" + t;
        if (w && rename0(path, to)) return to;
        const int k = errno;
        unlink(info.constData());
        if (k == EEXIST) continue;
        *err = QString::fromLocal8Bit(strerror(k));
        return {};
    }
    *err = "too many items with this name";
    return {};
}
QString Ops::fromTrash(const QString& t, const QString& orig0, QString* err) {
    QString orig = orig0.isEmpty() ? Trash::origin(t) : orig0;
    if (orig.isEmpty()) { *err = "its original place is unknown"; return {}; }
    QDir().mkpath(dirOf(orig));
    const QString info = Trash::info(t);
    if (exists(orig)) orig = join(dirOf(orig), uniqueName(dirOf(orig), base(orig)));
    if (!rename0(t, orig)) { *err = why(); return {}; }
    if (t.section("/files/", 1).count('/') == 0) QFile::remove(info);
    return orig;
}
Job* Ops::trash(const QStringList& src) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Moving to Trash:"), "delete", [src](Job* j) {
        j->rec.label = many(src, "Move to Trash:");
        for (const auto& s : src) {
            if (!j->checkpoint()) return;
            QString err;
            const QString t = toTrash(s, &err);
            if (t.isEmpty()) j->fail(QString("Couldn’t move “%1” to the Trash: %2").arg(base(s), err));
            else j->rec.steps << Step{Step::Trash, s, t};
        }
    });
}
Job* Ops::erase(const QStringList& src) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Deleting"), "delete_forever", [src](Job* j) {
        for (const auto& s : src) scan(j, enc(s), j->total, j->stop);
        for (const auto& s : src) {
            const QString info = s.contains("/files/") && (s.startsWith(Trash::home() + "/") || s.contains("/.Trash")) ? Trash::info(s) : QString();
            removeTree(j, s);
            if (!info.isEmpty() && !exists(s) && s.section("/files/", 1).count('/') == 0) QFile::remove(info);
        }
    });
}
Job* Ops::restore(const QStringList& ts) {
    if (ts.isEmpty()) return nullptr;
    return start(many(ts, "Putting back"), "restore_from_trash", [ts](Job* j) {
        j->rec.label = many(ts, "Put Back");
        for (const auto& t : ts) {
            QString err;
            const QString o = fromTrash(t, {}, &err);
            if (o.isEmpty()) j->fail(QString("Couldn’t put back “%1”: %2").arg(base(t), err));
            else j->rec.steps << Step{Step::Restore, t, o};
        }
    });
}
Job* Ops::emptyTrash() {
    QStringList all;
    for (const auto& e : Trash::list()) all << e.path;
    // an emptied trash can't be undone into
    m_undo.removeIf([](const Record& r) { for (const auto& s : r.steps) if (s.t == Step::Trash) return true; return false; });
    emit historyChanged();
    auto* j = erase(all);
    if (j) j->title = "Emptying the Trash";
    return j;
}
// ── undo ──
Record Ops::play(const Record& r, QStringList* errs) {
    Record inv{r.label, {}};
    for (auto it = r.steps.rbegin(); it != r.steps.rend(); ++it) {
        const Step& s = *it;
        QString err;
        if (s.t == Step::Move) {
            const QString back = exists(s.from) ? join(dirOf(s.from), uniqueName(dirOf(s.from), base(s.from))) : s.from;
            QDir().mkpath(dirOf(back));
            if (rename0(s.to, back)) { inv.steps << Step{Step::Move, s.to, back}; TagIndex::get()->moved(s.to, back); }
            else if (errno == EXDEV) { Job tmp; if (copyTree(&tmp, s.to, back)) { removeTree(nullptr, s.to); inv.steps << Step{Step::Move, s.to, back}; } else *errs << "Couldn’t move “" + base(s.to) + "” back"; }
            else *errs << QString("Couldn’t move “%1” back: %2").arg(base(s.to), why());
        } else if (s.t == Step::Trash) {                                                         // was trashed → put back
            const QString o = fromTrash(s.to, s.from, &err);
            if (o.isEmpty()) *errs << QString("Couldn’t put back “%1”: %2").arg(base(s.from), err);
            else inv.steps << Step{Step::Restore, s.to, o};
        } else {                                                                                 // was created or restored → trash
            const QString t = toTrash(s.to, &err);
            if (t.isEmpty()) *errs << QString("Couldn’t undo “%1”: %2").arg(base(s.to), err);
            else inv.steps << Step{Step::Trash, s.to, t};
        }
    }
    return inv;
}
void Ops::undo() {
    if (m_undo.isEmpty()) return;
    QStringList e;
    const Record inv = play(m_undo.takeLast(), &e);
    if (!inv.steps.isEmpty()) m_redo << inv;
    emit historyChanged();
    if (!e.isEmpty()) emit failed(e.first());
    QStringList c;
    for (const auto& s : inv.steps) if (s.t != Step::Trash) c << s.to;
    if (!c.isEmpty()) emit created(c);
}
void Ops::redo() {
    if (m_redo.isEmpty()) return;
    QStringList e;
    const Record inv = play(m_redo.takeLast(), &e);
    if (!inv.steps.isEmpty()) m_undo << inv;
    emit historyChanged();
    if (!e.isEmpty()) emit failed(e.first());
    QStringList c;
    for (const auto& s : inv.steps) if (s.t != Step::Trash) c << s.to;
    if (!c.isEmpty()) emit created(c);
}
// ── names ──
static QString badName(const QString& n) {
    if (n.trimmed().isEmpty()) return "The name can’t be empty.";
    if (n.contains('/')) return "A name can’t contain “/”.";
    if (n == "." || n == "..") return "That name is reserved.";
    if (enc(n).size() > 255) return "That name is too long.";
    return {};
}
QString Ops::rename(const QString& p, const QString& n) {
    if (n == base(p)) return {};
    if (const QString b = badName(n); !b.isEmpty()) return b;
    const QString to = join(dirOf(p), n);
    if (!rename0(p, to)) return errno == EEXIST ? QString("“%1” already exists here.").arg(n) : why();
    TagIndex::get()->moved(p, to);
    push({QString("Rename “%1”").arg(base(p)), {Step{Step::Move, p, to}}});
    emit created({to});
    return {};
}
QString Ops::renameMany(const QStringList& ps, const QStringList& ns) {
    QSet<QString> targets, sources(ps.begin(), ps.end());
    for (int i = 0; i < ps.size(); i++) {
        if (const QString b = badName(ns.value(i)); !b.isEmpty()) return b;
        const QString t = join(dirOf(ps[i]), ns[i]);
        if (targets.contains(t)) return QString("Two items would both be called “%1”.").arg(ns[i]);
        if (exists(t) && !sources.contains(t)) return QString("“%1” already exists here.").arg(ns[i]);
        targets << t;
    }
    Record r{QString("Rename %1 Items").arg(ps.size()), {}};
    QStringList out;
    const QString stamp = QString::number(QDateTime::currentMSecsSinceEpoch(), 36);
    QVector<int> todo;
    for (int i = 0; i < ps.size(); i++) {                                                        // through temporary names: swaps like a↔b work
        if (ns[i] == base(ps[i])) { out << ps[i]; continue; }
        const QString tmp = join(dirOf(ps[i]), QString(".cove-%1-%2").arg(stamp).arg(i));
        if (!rename0(ps[i], tmp)) { emit failed(QString("Couldn’t rename “%1”: %2").arg(base(ps[i]), why())); continue; }
        r.steps << Step{Step::Move, ps[i], tmp};
        todo << i;
    }
    for (int i : todo) {
        const QString tmp = join(dirOf(ps[i]), QString(".cove-%1-%2").arg(stamp).arg(i)), to = join(dirOf(ps[i]), ns[i]);
        if (!rename0(tmp, to)) { rename0(tmp, ps[i]); emit failed(QString("Couldn’t rename “%1”: %2").arg(base(ps[i]), why())); continue; }
        r.steps << Step{Step::Move, tmp, to};
        TagIndex::get()->moved(ps[i], to);
        out << to;
    }
    push(r);
    emit created(out);
    return {};
}
QString Ops::makeFolder(const QString& dir, const QString& name, const QStringList& into) {
    if (const QString b = badName(name); !b.isEmpty()) return "!" + b;
    const QString p = join(dir, uniqueName(dir, name));
    if (mkdir(enc(p).constData(), 0777) != 0) return "!" + why();
    Record r{into.isEmpty() ? "New Folder" : "New Folder with Selection", {Step{Step::Restore, QString(), p}}};
    for (const auto& s : into) if (const QString t = join(p, base(s)); rename0(s, t)) { r.steps << Step{Step::Move, s, t}; TagIndex::get()->moved(s, t); }
    push(r);
    emit created({p});
    return p;
}
QString Ops::makeFile(const QString& dir, const QString& name, const QString& templ) {
    if (const QString b = badName(name); !b.isEmpty()) return "!" + b;
    const QString p = join(dir, uniqueName(dir, name));
    if (!templ.isEmpty()) { if (!QFile::copy(templ, p)) return "!Couldn’t use the template"; }
    else {
        const int fd = open(enc(p).constData(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0666);
        if (fd < 0) return "!" + why();
        close(fd);
    }
    push({"New File", {Step{Step::Restore, QString(), p}}});
    emit created({p});
    return p;
}
void Ops::makeLink(const QStringList& src, const QString& dir) {
    Record r{"Make Link", {}};
    QStringList out;
    for (const auto& s : src) {
        const QString p = join(dir, uniqueName(dir, base(s), "link"));
        if (symlink(enc(s).constData(), enc(p).constData()) != 0) { emit failed(QString("Couldn’t make a link to “%1”: %2").arg(base(s), why())); continue; }
        r.steps << Step{Step::Restore, QString(), p};
        out << p;
    }
    push(r);
    if (!out.isEmpty()) emit created(out);
}
bool Ops::sameDrive(const QString& a, const QString& b) const {
    struct stat x, y;
    return lstat(enc(a).constData(), &x) == 0 && stat(enc(b).constData(), &y) == 0 && x.st_dev == y.st_dev;
}
// ── archives ──
int Ops::process(Job* j, const QString& prog, const QStringList& args, const QString& dir, QByteArray* err) {
    QProcess p;
    p.setWorkingDirectory(dir);
    p.setStandardInputFile(QProcess::nullDevice());
    p.start(prog, args);
    if (!p.waitForStarted(3000)) { *err = prog.toUtf8() + " isn’t installed"; return -1; }
    while (!p.waitForFinished(120)) {
        p.readAllStandardOutput();
        const QByteArray e = p.readAllStandardError();
        *err += e;
        if (const auto l = e.trimmed().split('\n').last(); l.startsWith("a ") || l.startsWith("x ")) j->say(QFile::decodeName(l.mid(2)).section('/', -1));
        if (!j->checkpoint()) { p.kill(); p.waitForFinished(2000); return -2; }
    }
    *err += p.readAllStandardError();
    return p.exitStatus() == QProcess::NormalExit ? p.exitCode() : -1;
}
static QByteArray reason(const QByteArray& e) {
    for (const auto& l : e.split('\n')) if (!l.startsWith("a ") && !l.startsWith("x ") && !l.trimmed().isEmpty()) return l.trimmed().left(200);
    return "unknown problem";
}
Job* Ops::compress(const QStringList& src, const QString& name, const QString& f, const QString& pw) {
    if (src.isEmpty()) return nullptr;
    return start(many(src, "Compressing"), "folder_zip", [src, name, f, pw](Job* j) {
        const QString dir = dirOf(src.first()), out = join(dir, uniqueName(dir, name + "." + f)), tmp = join(dir, ".cove-" + QString::number(QDateTime::currentMSecsSinceEpoch(), 36) + "." + f);
        QStringList names;
        for (const auto& s : src) names << "./" + base(s);
        QByteArray err;
        const bool seven = f == "7z" || !pw.isEmpty();
        QStringList a = seven ? QStringList{"a", "-bd", "-y", f == "7z" ? "-t7z" : "-tzip"} : QStringList{"-a", "-v", "-c", "-f", tmp, "--"};
        if (seven && !pw.isEmpty()) { a << "-p" + pw; if (f == "7z") a << "-mhe=on"; else a << "-mem=AES256"; }
        if (seven) a << "--" << tmp;
        const int rc = process(j, seven ? "7z" : "bsdtar", a + names, dir, &err);
        if (rc != 0 || !rename0(tmp, out)) { QFile::remove(tmp); if (!j->stop) j->fail("Couldn’t compress: " + QString::fromLocal8Bit(reason(err))); return; }
        j->rec = {many(src, "Compress"), {Step{Step::Restore, QString(), out}}};
        j->results << out;
    });
}
Job* Ops::extract(const QString& ar, const QString& dir, const QString& pw) {
    return start("Extracting “" + base(ar) + "”", "folder_zip", [ar, dir, pw](Job* j) {
        QTemporaryDir t(join(dir, ".cove-extract-XXXXXX"));                                       // unpack out of sight, then move into place
        if (!t.isValid()) { j->fail("Couldn’t write here: " + t.errorString()); return; }
        QByteArray err;
        int rc = pw.isEmpty() ? process(j, "bsdtar", {"-x", "-v", "-f", ar}, t.path(), &err) : 1;
        if (rc != 0 && !j->stop) {
            QByteArray e2;
            QDir(t.path()).removeRecursively();
            QDir().mkpath(t.path());
            rc = process(j, "7z", {"x", "-bd", "-y", "-p" + pw, "-o" + t.path(), "--", ar}, t.path(), &e2);
            if (rc != 0 && (e2.toLower().contains("password") || err.toLower().contains("passphrase") || err.toLower().contains("encrypt"))) { if (!j->stop) j->fail("PASSWORD:" + ar); return; }
            if (rc != 0 && !e2.isEmpty()) err = e2;
        }
        if (j->stop) return;
        if (rc != 0) { j->fail("Couldn’t extract “" + base(ar) + "”: " + QString::fromLocal8Bit(reason(err))); return; }
        const auto items = QDir(t.path()).entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
        const QString one = items.size() == 1 ? items.first() : base(ar).chopped(ext(base(ar)).size());
        const QString out = join(dir, uniqueName(dir, one));
        const bool ok = items.size() == 1 ? rename0(join(t.path(), one), out) : rename0(t.path(), out);
        if (!ok) { j->fail("Couldn’t place the extracted files: " + why()); return; }
        if (items.size() != 1) { t.setAutoRemove(false); chmod(enc(out).constData(), 0755); }
        j->rec = {"Extract “" + base(ar) + "”", {Step{Step::Restore, QString(), out}}};
        j->results << out;
    });
}
// ── clipboard, shared with other file managers ──
void Ops::clip(const QStringList& paths, bool cut) {
    if (paths.isEmpty()) return;
    auto* d = new QMimeData;
    QList<QUrl> urls;
    QByteArray  g = cut ? "cut" : "copy";
    for (const auto& p : paths) { urls << QUrl::fromLocalFile(p); g += "\n" + QUrl::fromLocalFile(p).toEncoded(); }
    d->setUrls(urls);
    d->setData("x-special/gnome-copied-files", g);
    d->setData("application/x-kde-cutselection", cut ? "1" : "0");
    d->setText(paths.join('\n'));
    QGuiApplication::clipboard()->setMimeData(d);
}
bool Ops::canPaste() const {
    const auto* d = QGuiApplication::clipboard()->mimeData();
    return d && (d->hasUrls() || d->hasImage() || d->hasFormat("x-special/gnome-copied-files"));
}
Job* Ops::paste(const QString& dir) {
    const auto* d = QGuiApplication::clipboard()->mimeData();
    if (!d) return nullptr;
    bool cut = d->data("application/x-kde-cutselection").startsWith('1');
    QStringList src;
    for (const auto& l : d->data("x-special/gnome-copied-files").split('\n')) {
        if (l == "cut") cut = true;
        else if (l.startsWith("file://")) src << QUrl::fromEncoded(l.trimmed()).toLocalFile();
    }
    if (src.isEmpty()) for (const auto& u : d->urls()) if (u.isLocalFile()) src << u.toLocalFile();
    if (src.isEmpty()) {
        if (!d->hasImage()) return nullptr;
        const QImage  im = qvariant_cast<QImage>(d->imageData());
        const QString p = join(dir, uniqueName(dir, "Pasted Image " + QDateTime::currentDateTime().toString("yyyy-MM-dd 'at' HH.mm.ss") + ".png"));
        if (im.isNull() || !im.save(p)) { emit failed("Couldn’t save the picture from the clipboard"); return nullptr; }
        push({"Paste Image", {Step{Step::Restore, QString(), p}}});
        emit created({p});
        return nullptr;
    }
    if (!cut) return copy(src, dir);
    QGuiApplication::clipboard()->clear();
    return move(src, dir);
}
