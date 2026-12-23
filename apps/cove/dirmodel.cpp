#include "dirmodel.h"
#include <QCollator>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QXmlStreamReader>
#include <QtConcurrent>
#include <algorithm>
#include <dirent.h>
#include <numeric>
#include <sys/inotify.h>
#include <sys/statvfs.h>
#include <unistd.h>
#include "tags.h"
#include "trash.h"

DirModel::DirModel(QObject* p) : QAbstractListModel(p), m_gen(std::make_shared<std::atomic<int>>(0)) {
    m_again.setSingleShot(true);
    m_again.setInterval(90);
    connect(&m_again, &QTimer::timeout, this, [this] { start(false); });
    m_flush.setInterval(90);
    connect(&m_flush, &QTimer::timeout, this, [this] { flushSearch(false); });
    connect(TagIndex::get(), &TagIndex::changed, this, [this](const QString& path) {
        if (m_path.startsWith("tag:")) return m_again.start();
        for (auto* v : {&m_all, &m_rows})
            for (auto& e : *v) if (e.path == path) { e.tags = readTags(QFile::encodeName(path)); if (e.dir) e.look = readLook(QFile::encodeName(path)); }
        if (const int i = indexOf(path); i >= 0) emit dataChanged(index(i), index(i), {Tags, Look});
    });
}
DirModel::~DirModel() {
    ++*m_gen;
    if (m_proc) { m_proc->disconnect(this); m_proc->kill(); m_proc->waitForFinished(200); }
    if (m_ifd >= 0) ::close(m_ifd);
}

QHash<int, QByteArray> DirModel::roleNames() const {
    return {{Name, "name"}, {Path, "path"}, {IsDir, "isDir"}, {Size, "size"}, {MTime, "mtime"}, {KindR, "kind"}, {Comment, "comment"}, {Icon, "icon"}, {Thumb, "thumb"},
        {Hidden, "isHidden"}, {Link, "isLink"}, {Broken, "broken"}, {Tags, "tags"}, {Selected, "selected"}, {Section, "section"}, {Count, "items"}, {Orig, "orig"}, {Mime, "mime"}, {BTime, "btime"}, {Look, "look"}};
}
static bool thumbable(const Entry& e) {
    return e.size > 0 && (e.k.kind == "image" || e.k.kind == "video" || e.k.kind == "pdf" || (e.k.kind == "audio" && e.size < 200'000'000)) && !e.broken;
}
QVariant DirModel::data(const QModelIndex& ix, int r) const {
    if (ix.row() < 0 || ix.row() >= m_rows.size()) return {};
    const Entry& e = m_rows[ix.row()];
    switch (r) {
        case Name: return e.name;
        case Path: return e.path;
        case IsDir: return e.dir;
        case Size: return double(e.size);
        case MTime: return QDateTime::fromSecsSinceEpoch(e.mtime);
        case BTime: return QDateTime::fromSecsSinceEpoch(e.btime);
        case KindR: return e.k.kind;
        case Comment: return e.k.comment;
        case Mime: return e.k.mime;
        case Icon: return e.k.icon;
        case Thumb: return thumbable(e) ? "image://thumb/" + QString::number(e.mtime) + "/" + QString::fromLatin1(QUrl::toPercentEncoding(e.path)) : QString();
        case Hidden: return e.hidden;
        case Link: return e.link;
        case Broken: return e.broken;
        case Tags: return e.tags;
        case Look: return e.look;
        case Selected: return m_sel.contains(e.path);
        case Section: return section(e, m_group);
        case Count: return e.count;
        case Orig: return e.orig;
    }
    return {};
}
QVariantMap DirModel::get(int i) const {
    QVariantMap m;
    if (i < 0 || i >= m_rows.size()) return m;
    const auto r = roleNames();
    for (auto it = r.begin(); it != r.end(); ++it) m[QString::fromLatin1(it.value())] = data(index(i), it.key());
    return m;
}
int DirModel::indexOf(const QString& p) const {
    for (int i = 0; i < m_rows.size(); i++) if (m_rows[i].path == p) return i;
    return -1;
}

// ── loading ──
static int countDir(const QByteArray& p) {
    DIR* d = opendir(p.constData());
    if (!d) return -1;
    int n = 0;
    while (dirent* e = readdir(d)) if (e->d_name[0] != '.') n++;
    closedir(d);
    return n;
}
DirModel::Rows DirModel::list(const QString& path, QString* err, const std::shared_ptr<std::atomic<int>>& gen, int g) {
    Rows out;
    if (path == "trash:") return Trash::list();
    if (path == "recents:") {
        QFile f(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/recently-used.xbel");
        if (!f.open(QIODevice::ReadOnly)) return out;
        QXmlStreamReader x(&f);
        while (!x.atEnd()) {
            if (x.readNext() != QXmlStreamReader::StartElement || x.name() != u"bookmark") continue;
            const QUrl u(x.attributes().value("href").toString());
            Entry e;
            if (!u.isLocalFile() || !statEntry(u.toLocalFile(), e) || e.dir) continue;
            e.extra = QDateTime::fromString(x.attributes().value("visited").toString(), Qt::ISODate).toSecsSinceEpoch();
            out << e;
        }
        std::sort(out.begin(), out.end(), [](const Entry& a, const Entry& b) { return a.extra > b.extra; });
        if (out.size() > 200) out.resize(200);
        return out;
    }
    if (path.startsWith("tag:")) {
        for (const auto& p : TagIndex::get()->paths(path.mid(4))) {
            Entry e;
            if (statEntry(p, e) && e.tags.contains(path.mid(4))) out << e;
        }
        return out;
    }
    const QByteArray p = QFile::encodeName(path);
    DIR* d = opendir(p.constData());
    if (!d) { *err = QString::fromLocal8Bit(strerror(errno)); return out; }
    QVector<QByteArray> names;
    while (dirent* e = readdir(d)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) names << e->d_name;
    closedir(d);
    const QString base = path == "/" ? "/" : path + "/";
    const bool sniff = names.size() < 1500;
    out.resize(names.size());
    std::vector<int> idx(names.size());
    std::iota(idx.begin(), idx.end(), 0);
    const auto one = [&](int i) {
        if (*gen != g) return;
        Entry& e = out[i];
        e.name = QFile::decodeName(names[i]);
        if (!statEntry(base + e.name, e, sniff)) e.path.clear();
        else if (e.dir && names.size() < 3000) e.count = countDir(QFile::encodeName(e.path));
    };
    if (names.size() > 256) { out.detach(); QtConcurrent::blockingMap(idx, one); }
    else for (int i : idx) one(i);
    out.removeIf([](const Entry& e) { return e.path.isEmpty(); });
    return out;
}
QString DirModel::section(const Entry& e, const QString& g) {
    if (g.isEmpty()) return {};
    if (g == "kind") {
        static const QHash<QString, QString> n{{"folder", "Folders"}, {"image", "Images"}, {"video", "Movies"}, {"audio", "Music"}, {"pdf", "PDF Documents"}, {"doc", "Documents"}, {"text", "Text"}, {"code", "Developer"}, {"archive", "Archives"}, {"font", "Fonts"}, {"app", "Applications"}};
        return n.value(e.k.kind, "Other");
    }
    if (g == "date") {
        const qint64 d = QDateTime::fromSecsSinceEpoch(e.mtime).date().daysTo(QDate::currentDate());
        return d <= 0 ? "Today" : d == 1 ? "Yesterday" : d < 7 ? "Previous 7 Days" : d < 30 ? "Previous 30 Days" : QDateTime::fromSecsSinceEpoch(e.mtime).toString("yyyy");
    }
    if (g == "size") return e.dir ? "Folders" : e.size >= 1'000'000'000 ? "Over 1 GB" : e.size >= 100'000'000 ? "100 MB – 1 GB" : e.size >= 1'000'000 ? "1 – 100 MB" : "Under 1 MB";
    if (g == "tags") return e.tags.isEmpty() ? "No Tags" : e.tags.first();
    return e.name.left(1).toUpper();
}
DirModel::Rows DirModel::arrange(const Rows& all, const Order& o, bool ranked) {
    QVector<int> ix;
    ix.reserve(all.size());
    QList<QRegularExpression> globs;
    QStringList types;
    for (const auto& a : o.accept) {
        if (a.startsWith("m:")) types << a.mid(2);
        else globs << QRegularExpression(QRegularExpression::wildcardToRegularExpression(a.mid(2), QRegularExpression::NonPathWildcardConversion), QRegularExpression::CaseInsensitiveOption);
    }
    QHash<QString, bool> known;
    const auto wanted = [&](const Entry& e) {
        if (e.dir) return true;
        if (o.dirsOnly) return false;
        if (o.accept.isEmpty()) return true;
        for (const auto& g : globs) if (g.match(e.name).hasMatch()) return true;
        if (types.isEmpty()) return false;
        if (const auto k = known.constFind(e.k.mime); k != known.constEnd()) return *k;
        const auto m = QMimeDatabase().mimeTypeForName(e.k.mime);
        bool       ok = false;
        for (const auto& t : types) ok = ok || t == "*/*" || (t.endsWith("/*") ? e.k.mime.startsWith(t.chopped(1)) : e.k.mime == t || (m.isValid() && m.inherits(t)));
        return known[e.k.mime] = ok;
    };
    for (int i = 0; i < all.size(); i++) {
        if (!o.hidden && all[i].hidden && !ranked) continue;
        if (!o.filter.isEmpty() && !all[i].name.contains(o.filter, Qt::CaseInsensitive)) continue;
        if (!wanted(all[i])) continue;
        ix << i;
    }
    QCollator c;
    c.setNumericMode(true);
    c.setCaseSensitivity(Qt::CaseInsensitive);
    std::vector<QCollatorSortKey> keys;
    keys.reserve(all.size());
    for (const auto& e : all) keys.push_back(c.sortKey(e.name));
    static const QStringList kinds{"folder", "app", "image", "video", "audio", "pdf", "doc", "text", "code", "archive", "font", "other"};
    const auto rank = [&](const Entry& e) -> qint64 {
        if (o.group == "kind") return kinds.indexOf(e.k.kind);
        if (o.group == "date") return QDateTime::fromSecsSinceEpoch(e.mtime).date().daysTo(QDate::currentDate());
        if (o.group == "size") return e.dir ? -1 : e.size >= 1'000'000'000 ? 0 : e.size >= 100'000'000 ? 1 : e.size >= 1'000'000 ? 2 : 3;
        return 0;
    };
    const bool grouped = !o.group.isEmpty();
    const bool natural = o.sort == "natural";
    if (!natural) std::stable_sort(ix.begin(), ix.end(), [&](int a, int b) {
        const Entry &x = all[a], &y = all[b];
        if (grouped) {
            if (o.group == "tags") { const QString s = section(x, "tags"), t = section(y, "tags"); if (s != t) return x.tags.isEmpty() != y.tags.isEmpty() ? !x.tags.isEmpty() : s < t; }
            else if (o.group == "date") { if (section(x, "date") != section(y, "date")) return rank(x) < rank(y); }
            else if (const qint64 r = rank(x), s = rank(y); r != s) return r < s;
        }
        if (o.first && x.dir != y.dir) return x.dir;
        int r = 0;
        const auto cmp = [](auto p, auto q) { return p < q ? -1 : p > q ? 1 : 0; };
        if (o.sort == "size") r = x.dir && y.dir ? cmp(x.count, y.count) : cmp(x.size, y.size);
        else if (o.sort == "modified") r = cmp(x.mtime, y.mtime);
        else if (o.sort == "created") r = cmp(x.btime, y.btime);
        else if (o.sort == "opened") r = cmp(x.atime, y.atime);
        else if (o.sort == "kind") r = QString::compare(x.k.comment, y.k.comment);
        else if (o.sort == "tags") r = QString::compare(x.tags.join(','), y.tags.join(','));
        if (!r) { r = keys[a].compare(keys[b]); if (o.sort != "name") return r < 0; }
        return o.desc ? r > 0 : r < 0;
    });
    Rows out;
    out.reserve(ix.size());
    for (int i : ix) out << all[i];
    return out;
}

void DirModel::setPath(const QString& p0) {
    QString p = p0;
    if (p.startsWith("file://")) p = QUrl(p).toLocalFile();
    if (p.startsWith('/')) p = QDir::cleanPath(p);
    if (p == m_path) return;
    m_path = p;
    m_quiet = false;
    m_filter.clear();
    emit filterChanged();
    emit pathChanged();
    start(true);
}
void DirModel::reload() { start(false); }
void DirModel::refresh() { if (m_path.startsWith("search:") && !m_loading) { m_quiet = true; start(false); } }
void DirModel::start(bool fresh) {
    const int g = ++*m_gen;
    if (m_proc) { m_proc->disconnect(this); m_proc->kill(); m_proc->deleteLater(); m_proc = nullptr; m_flush.stop(); }
    if (m_path.isEmpty()) return;
    if (fresh) watch();
    if (!m_loading) { m_loading = true; emit loadingChanged(); }
    if (m_path.startsWith("search:")) return startSearch();
    const QString path = m_path;
    const Order   o = order();
    auto          gen = m_gen;
    struct R { Rows all, rows; QString err; double free = -1; bool w = true; };
    auto f = QtConcurrent::run([path, o, gen, g] {
        R r;
        r.all = list(path, &r.err, gen, g);
        const bool natural = path == "recents:" && o.sort == "name" && o.group.isEmpty();
        Order q = o;
        if (natural) q.sort = "natural";
        r.rows = arrange(r.all, q, !path.startsWith('/'));
        if (path.startsWith('/')) {
            struct statvfs v;
            const QByteArray p = QFile::encodeName(path);
            if (statvfs(p.constData(), &v) == 0) r.free = double(v.f_bavail) * v.f_frsize;
            r.w = access(p.constData(), W_OK) == 0;
        } else r.w = false;
        return r;
    });
    f.then(this, [this, g, fresh](R r) {
        if (*m_gen != g) return;
        m_loading = false;
        m_error = r.err;
        m_free = r.free;
        m_writable = r.w;
        m_all = std::move(r.all);
        if (!m_error.isEmpty() && !fresh && !QFile::exists(m_path)) emit gone();
        apply(std::move(r.rows), fresh);
        emit loadingChanged();
        emit loaded();
    });
}
void DirModel::resort() {
    if (m_path.isEmpty()) return;
    Order o = order();
    if (m_path == "recents:" && o.sort == "name" && o.group.isEmpty()) o.sort = "natural";
    if (m_path.startsWith("search:") && o.sort == "name" && o.group.isEmpty()) o.sort = "natural";
    apply(arrange(m_all, o, !m_path.startsWith('/')), false);
}
void DirModel::apply(Rows rows, bool fresh) {
    const QString cur = m_cur >= 0 && m_cur < m_rows.size() ? m_rows[m_cur].path : QString();
    bool reset = fresh || rows.isEmpty() || m_rows.isEmpty();
    if (!reset) {
        QHash<QString, int> to;
        to.reserve(rows.size());
        for (int i = 0; i < rows.size(); i++) to[rows[i].path] = i;
        int removed = 0, last = -1;
        for (const auto& e : m_rows) {
            const auto it = to.constFind(e.path);
            if (it == to.cend()) removed++;
            else if (*it < last) { reset = true; break; }          // order changed
            else last = *it;
        }
        if (removed > 300 || rows.size() - (m_rows.size() - removed) > 300) reset = true;
        if (!reset) {
            for (int i = m_rows.size() - 1; i >= 0; i--)
                if (!to.contains(m_rows[i].path)) { beginRemoveRows({}, i, i); m_rows.removeAt(i); endRemoveRows(); }
            for (int i = 0; i < rows.size(); i++) {
                if (i < m_rows.size() && m_rows[i].path == rows[i].path) {
                    if (!m_rows[i].same(rows[i]) || m_rows[i].count != rows[i].count) { m_rows[i] = rows[i]; emit dataChanged(index(i), index(i)); }
                } else { beginInsertRows({}, i, i); m_rows.insert(i, rows[i]); endInsertRows(); }
            }
        }
    }
    if (reset) { beginResetModel(); m_rows = std::move(rows); endResetModel(); }
    if (fresh) { m_sel.clear(); m_cur = m_anchor = -1; }
    else {
        QSet<QString> have;
        for (const auto& e : m_rows) have << e.path;
        m_sel.intersect(have);
        m_cur = cur.isEmpty() ? -1 : indexOf(cur);
        m_anchor = m_cur;
    }
    if (!m_want.isEmpty()) {
        int first = -1;
        QSet<QString> s;
        for (const auto& p : m_want) if (const int i = indexOf(p); i >= 0) { s << p; if (first < 0 || i < first) first = i; }
        if (first >= 0) { m_sel = s; m_cur = m_anchor = first; m_want.clear(); emit dataChanged(index(0), index(m_rows.size() - 1), {Selected}); emit revealed(first); }
    }
    emit countChanged();
    emit currentChanged();
    emit selectionChanged();
}
void DirModel::watch() {
    if (m_ifd < 0) {
        m_ifd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
        m_note = new QSocketNotifier(m_ifd, QSocketNotifier::Read, this);
        connect(m_note, &QSocketNotifier::activated, this, [this] {
            alignas(inotify_event) char b[16384];
            while (::read(m_ifd, b, sizeof b) > 0) {}
            if (!m_again.isActive()) m_again.start();
        });
    }
    if (m_wd >= 0) inotify_rm_watch(m_ifd, m_wd);
    const QString p = m_path == "trash:" ? Trash::home() + "/files" : m_path;
    m_wd = p.startsWith('/') ? inotify_add_watch(m_ifd, QFile::encodeName(p).constData(), IN_CREATE | IN_DELETE | IN_MOVE | IN_CLOSE_WRITE | IN_ATTRIB | IN_DELETE_SELF | IN_MOVE_SELF | IN_ONLYDIR) : -1;
}

// ── search: "invoice kind:pdf size:>1mb modified:week ext:pdf tag:red in:contents" ──
static qint64 parseSize(QString s) {
    s = s.toLower();
    double k = 1;
    if (s.endsWith("kb") || s.endsWith("k")) k = 1e3; else if (s.endsWith("mb") || s.endsWith("m")) k = 1e6; else if (s.endsWith("gb") || s.endsWith("g")) k = 1e9;
    s.remove(QRegularExpression("[^0-9.]"));
    return qint64(s.toDouble() * k);
}
static int daysOf(const QString& t) { return t == "today" ? 0 : t == "yesterday" ? 1 : t == "week" ? 7 : t == "month" ? 31 : t == "year" ? 366 : -1; }
void DirModel::startSearch() {
    const QString scope = m_path.mid(7).section('?', 0, 0), query = m_path.section('?', 1);
    m_terms.clear();
    QStringList words;
    for (const auto& w : query.split(' ', Qt::SkipEmptyParts)) {
        const int i = w.indexOf(':');
        if (i > 0 && QStringList{"kind", "size", "ext", "modified", "tag", "in"}.contains(w.left(i).toLower())) m_terms[w.left(i).toLower()] = w.mid(i + 1).toLower();
        else words << w;
    }
    const QString text = words.join(' ');
    m_terms["text"] = text;
    m_all.clear();
    m_buf.clear();
    const bool quiet = m_quiet, content = (m_content || m_terms.value("in").toString().startsWith("content")) && !text.isEmpty();
    m_terms["content"] = content;
    if (text.isEmpty() && m_terms.size() - (m_terms.contains("in") ? 1 : 0) == 2) { m_loading = false; apply({}, true); emit loadingChanged(); return; }
    if (m_terms.contains("tag") && !content) {                      // tagged files are known already
        if (!quiet) apply({}, true);
        const QString t = m_terms["tag"].toString(), in = scope == "/" ? scope : scope + "/";
        QByteArray b;
        for (const auto& p : TagIndex::get()->paths(t.left(1).toUpper() + t.mid(1)))
            if (p.startsWith(in) && (text.isEmpty() || p.section('/', -1).contains(text, Qt::CaseInsensitive))) b += QFile::encodeName(p) + '\0';
        m_buf = b;
        const int g = *m_gen;
        QTimer::singleShot(0, this, [this, g] { if (*m_gen == g) flushSearch(true); });
        return;
    }
    m_proc = new QProcess(this);
    QStringList a;
    if (content) {
        a << "-l" << "-0" << "-i" << "-F" << "--no-messages" << "--max-filesize" << "20M";
        if (m_hidden) a << "--hidden";
        a << "-e" << text << "--" << scope;
        m_proc->setProgram("rg");
    } else {
        a << "-0" << "-i" << "-a" << "-I" << "--exclude" << "/proc" << "--exclude" << "/sys";
        if (m_hidden) a << "-H";
        if (m_terms.contains("ext")) a << "-e" << m_terms["ext"].toString();
        // the filters go to fd: it is much faster than looking at every file here
        if (const QString k = m_terms.value("kind").toString(); k == "folder") a << "-t" << "d";
        else if (!k.isEmpty()) { a << "-t" << "f" << "-t" << "l"; for (const auto& x : suffixesOf(k)) a << "-e" << x; }
        if (const QString z = m_terms.value("size").toString(); !z.isEmpty()) a << "-S" << (z.startsWith('<') ? "-" : "+") + QString::number(parseSize(z)) + "b";
        if (const int d = daysOf(m_terms.value("modified").toString()); d >= 0) a << "--changed-within" << QDate::currentDate().addDays(-d).toString("yyyy-MM-dd") + " 00:00:00";
        if (text.contains('*') || text.contains('?')) a << "-g"; else a << "-F";
        a << "--" << text << scope;
        m_proc->setProgram("fd");
    }
    m_proc->setArguments(a);
    m_proc->setStandardErrorFile(QProcess::nullDevice());
    connect(m_proc, &QProcess::readyReadStandardOutput, this, [this] { m_buf += m_proc->readAllStandardOutput(); if (!m_flush.isActive()) m_flush.start(); });
    connect(m_proc, &QProcess::finished, this, [this] { m_buf += m_proc->readAllStandardOutput(); m_proc->deleteLater(); m_proc = nullptr; m_flush.stop(); flushSearch(true); });
    connect(m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) { m_loading = false; m_error = "Search tool not found"; emit loadingChanged(); } });
    if (!quiet) apply({}, true);
    m_proc->start(QIODevice::ReadOnly);
}
void DirModel::flushSearch(bool done) {
    const int end = m_buf.lastIndexOf('\0');
    if (end >= 0) {
        const auto parts = m_buf.left(end).split('\0');
        m_buf.remove(0, end + 1);
        const QDate today = QDate::currentDate();
        for (const auto& p : parts) {
            if (p.isEmpty() || m_all.size() >= 5000) continue;
            QString s = QFile::decodeName(p);
            while (s.size() > 1 && s.endsWith('/')) s.chop(1);
            Entry e;
            if (!statEntry(s, e, false)) continue;
            if (m_terms.contains("kind") && !ofKind(e.k, m_terms["kind"].toString())) continue;
            if (m_terms.contains("ext") && ext(e.name) != "." + m_terms["ext"].toString()) continue;
            if (m_terms.contains("tag") && !e.tags.join(',').contains(m_terms["tag"].toString(), Qt::CaseInsensitive)) continue;
            if (m_terms.contains("size")) {
                const QString t = m_terms["size"].toString();
                const qint64 n = parseSize(t);
                if (e.dir || (t.startsWith('<') ? e.size >= n : e.size < n)) continue;
            }
            if (m_terms.contains("modified")) {
                const QString t = m_terms["modified"].toString();
                const int most = daysOf(t);
                if (most >= 0 && QDateTime::fromSecsSinceEpoch(e.mtime).date().daysTo(today) > most) continue;
            }
            m_all << e;
        }
        const QString q = m_terms["text"].toString();
        if (!q.isEmpty() && !m_terms["content"].toBool()) {
            const auto score = [&](const Entry& e) { const int i = e.name.indexOf(q, 0, Qt::CaseInsensitive); return (i == 0 ? 0 : 1000) + (e.name.size() == q.size() ? -500 : 0) + e.path.count('/') * 10 + int(e.name.size()) / 4; };
            std::stable_sort(m_all.begin(), m_all.end(), [&](const Entry& a, const Entry& b) { return score(a) < score(b); });
        }
        if (!m_quiet) resort();
    }
    if (done && m_quiet) { m_quiet = false; resort(); }
    if (done) { m_loading = false; emit loadingChanged(); emit loaded(); }
}

// ── selection ──
void DirModel::setCurrent(int i) {
    i = qBound(-1, i, int(m_rows.size()) - 1);
    if (i == m_cur) return;
    m_cur = i;
    emit currentChanged();
}
double DirModel::selSize() const {
    double n = 0;
    for (const auto& e : m_rows) if (m_sel.contains(e.path)) n += e.size;
    return n;
}
QStringList DirModel::selected() const {
    QStringList l;
    for (const auto& e : m_rows) if (m_sel.contains(e.path)) l << e.path;
    return l;
}
void DirModel::touched(const QSet<QString>& before) {
    int a = -1, b = -1;
    for (int i = 0; i < m_rows.size(); i++)
        if (before.contains(m_rows[i].path) != m_sel.contains(m_rows[i].path)) { if (a < 0) a = i; b = i; }
    if (a >= 0) emit dataChanged(index(a), index(b), {Selected});
    emit selectionChanged();
}
void DirModel::click(int i, bool toggle, bool range) {
    if (i < 0 || i >= m_rows.size()) return clear();
    const auto before = m_sel;
    if (m_single) toggle = range = false;
    if (range) {
        const int a = m_anchor < 0 ? 0 : m_anchor;
        if (!toggle) m_sel.clear();
        for (int k = qMin(a, i); k <= qMax(a, i); k++) m_sel << m_rows[k].path;
    } else if (toggle) {
        if (!m_sel.remove(m_rows[i].path)) m_sel << m_rows[i].path;
        m_anchor = i;
    } else { m_sel = {m_rows[i].path}; m_anchor = i; }
    setCurrent(i);
    touched(before);
}
void DirModel::selectMany(const QVariantList& idx, const QStringList& keep) {
    const auto before = m_sel;
    m_sel = QSet<QString>(keep.begin(), keep.end());
    for (const auto& v : idx) if (const int i = v.toInt(); i >= 0 && i < m_rows.size()) m_sel << m_rows[i].path;
    if (m_single && m_sel.size() > 1) m_sel = {m_rows[idx.last().toInt()].path};
    if (!idx.isEmpty()) { setCurrent(idx.last().toInt()); m_anchor = idx.first().toInt(); }
    touched(before);
}
void DirModel::selectAll() { if (m_single) return; const auto b = m_sel; for (const auto& e : m_rows) m_sel << e.path; touched(b); }
void DirModel::invert() { if (m_single) return; const auto b = m_sel; QSet<QString> n; for (const auto& e : m_rows) if (!b.contains(e.path)) n << e.path; m_sel = n; touched(b); }
void DirModel::clear() { const auto b = m_sel; m_sel.clear(); touched(b); }
void DirModel::selectPaths(const QStringList& paths) {
    const auto b = m_sel;
    QSet<QString> s;
    int first = -1;
    for (const auto& p : paths) if (const int i = indexOf(p); i >= 0) { s << p; if (first < 0 || i < first) first = i; }
    if (s.isEmpty()) { m_want = paths; return; }
    if (s.size() < paths.size()) m_want = paths;
    m_sel = s;
    m_cur = m_anchor = first;
    emit currentChanged();
    touched(b);
    emit revealed(first);
}
void DirModel::selectPattern(const QString& g) {
    const auto re = QRegularExpression::fromWildcard(g, Qt::CaseInsensitive);
    const auto b = m_sel;
    m_sel.clear();
    for (const auto& e : m_rows) if (re.match(e.name).hasMatch()) m_sel << e.path;
    touched(b);
}
int DirModel::typeAhead(const QString& s) const {
    for (int i = 0; i < m_rows.size(); i++) if (m_rows[i].name.startsWith(s, Qt::CaseInsensitive)) return i;
    for (int i = 0; i < m_rows.size(); i++) if (m_rows[i].name.contains(s, Qt::CaseInsensitive)) return i;
    return -1;
}
