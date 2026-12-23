// exercises the file engine in a throwaway HOME: rice-cove-test (never touches real files)
#include "../ops.h"
#include "../trash.h"
#include <QDir>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QTimer>
#include <cstdio>
#include <sys/stat.h>
#include <unistd.h>
static int bad = 0, good = 0;
#define OK(x) do { if (x) good++; else { bad++; printf("FAIL line %d: %s\n", __LINE__, #x); } } while (0)
static void put(const QString& p, const QByteArray& b) { QDir().mkpath(p.section('/', 0, -2)); QFile f(p); if (f.open(QIODevice::WriteOnly)) f.write(b); }
static QByteArray get(const QString& p) { QFile f(p); return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray("<none>"); }
static int count(const QString& d) { return QDir(d).entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot).size(); }
static QStringList errs;
static void wait(Job* j, const QString& answer = {}, bool all = true) {
    if (!j) return;
    QEventLoop l;
    if (!answer.isEmpty()) QObject::connect(j, &Job::conflictChanged, &l, [&] { if (j->state() == "conflict") j->resolve(answer, all); }, Qt::QueuedConnection);
    QObject::connect(j, &Job::finished, &l, [&] { errs = j->errors(); l.quit(); });
    l.exec();
}
int main(int c, char** v) {
    QTemporaryDir t(QDir::homePath() + "/.cache/cove-test-XXXXXX"), shm("/dev/shm/cove-test-XXXXXX");
    const QString h = t.path(), a = h + "/a", b = h + "/b";
    qputenv("HOME", h.toUtf8()); qputenv("XDG_DATA_HOME", (h + "/.local/share").toUtf8()); qputenv("MACOS_STATE", (h + "/state").toUtf8()); qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(c, v);
    QDir().mkpath(a); QDir().mkpath(b);
    Ops o;
    const QByteArray big(9 << 20, 'x');
    put(a + "/one.txt", "1"); put(a + "/dir/sub/deep.bin", big); put(a + "/dir/x.sh", "#!"); ::chmod((a + "/dir/x.sh").toUtf8(), 0750); ::symlink("one.txt", (a + "/ln").toUtf8());
    // copy
    wait(o.copy({a + "/one.txt", a + "/dir", a + "/ln"}, b));
    OK(get(b + "/one.txt") == "1"); OK(get(b + "/dir/sub/deep.bin") == big); OK(QFileInfo(b + "/ln").isSymLink()); OK(errs.isEmpty());
    struct stat s; stat((b + "/dir/x.sh").toUtf8(), &s); OK((s.st_mode & 0777) == 0750);
    struct stat s1; stat((a + "/one.txt").toUtf8(), &s); stat((b + "/one.txt").toUtf8(), &s1); OK(s.st_mtime == s1.st_mtime);
    o.undo(); OK(count(b) == 0); OK(get(a + "/one.txt") == "1");
    o.redo(); OK(get(b + "/dir/sub/deep.bin") == big);
    // conflicts
    put(a + "/one.txt", "new"); put(b + "/one.txt", "old");
    wait(o.copy({a + "/one.txt"}, b), "skip"); OK(get(b + "/one.txt") == "old");
    wait(o.copy({a + "/one.txt"}, b), "both"); OK(get(b + "/one 2.txt") == "new"); OK(get(b + "/one.txt") == "old");
    wait(o.copy({a + "/one.txt"}, b), "replace"); OK(get(b + "/one.txt") == "new");
    o.undo(); OK(get(b + "/one.txt") == "old");
    put(b + "/dir/extra", "keep"); put(a + "/dir/fresh", "f");
    wait(o.copy({a + "/dir"}, b), "merge"); OK(get(b + "/dir/fresh") == "f"); OK(get(b + "/dir/extra") == "keep"); OK(get(b + "/dir/sub/deep.bin") == big);
    wait(o.copy({a + "/one.txt"}, b), "cancel"); OK(get(b + "/one.txt") == "old");
    // into itself, same place
    wait(o.copy({a + "/dir"}, a + "/dir/sub")); OK(!errs.isEmpty()); OK(!QFile::exists(a + "/dir/sub/dir"));
    wait(o.move({a + "/dir"}, a + "/dir")); OK(!errs.isEmpty()); OK(get(a + "/dir/fresh") == "f");
    wait(o.move({a + "/one.txt"}, a)); OK(get(a + "/one.txt") == "new"); OK(!QFile::exists(a + "/one copy.txt"));
    wait(o.duplicate({a + "/one.txt"})); OK(get(a + "/one copy.txt") == "new"); wait(o.duplicate({a + "/one.txt"})); OK(get(a + "/one copy 2.txt") == "new");
    // move, same and other drive
    wait(o.move({a + "/one copy.txt"}, b)); OK(!QFile::exists(a + "/one copy.txt")); OK(get(b + "/one copy.txt") == "new"); o.undo(); OK(get(a + "/one copy.txt") == "new"); OK(!QFile::exists(b + "/one copy.txt"));
    wait(o.move({a + "/dir"}, shm.path())); OK(!QFile::exists(a + "/dir")); OK(get(shm.path() + "/dir/sub/deep.bin") == big); o.undo(); OK(get(a + "/dir/sub/deep.bin") == big); OK(!QFile::exists(shm.path() + "/dir"));
    // unwritable target: the source must survive a failed move
    QDir().mkpath(h + "/ro"); ::chmod((h + "/ro").toUtf8(), 0555); wait(o.move({a + "/one.txt"}, h + "/ro")); OK(!errs.isEmpty()); OK(get(a + "/one.txt") == "new"); ::chmod((h + "/ro").toUtf8(), 0755);
    // names
    put(a + "/p", "P"); put(a + "/q", "Q");
    OK(o.renameMany({a + "/p", a + "/q"}, {"q", "p"}).isEmpty()); OK(get(a + "/p") == "Q"); OK(get(a + "/q") == "P"); o.undo(); OK(get(a + "/p") == "P"); OK(get(a + "/q") == "Q");
    OK(!o.rename(a + "/p", "q").isEmpty()); OK(!o.rename(a + "/p", "x/y").isEmpty()); OK(!o.rename(a + "/p", "").isEmpty()); OK(!o.renameMany({a + "/p", a + "/q"}, {"z", "z"}).isEmpty()); OK(get(a + "/p") == "P");
    OK(o.rename(a + "/p", "ünï 'quote\" #%.txt").isEmpty()); OK(get(a + "/ünï 'quote\" #%.txt") == "P"); o.undo(); OK(get(a + "/p") == "P");
    // trash
    wait(o.trash({a + "/p", a + "/dir"})); OK(!QFile::exists(a + "/p")); OK(Trash::list().size() >= 2); OK(count(h + "/.local/share/Trash/info") == count(h + "/.local/share/Trash/files"));
    o.undo(); OK(get(a + "/p") == "P"); OK(get(a + "/dir/fresh") == "f");
    put(a + "/ä b#.txt", "t"); wait(o.trash({a + "/ä b#.txt"})); QString tr; for (const auto& e : Trash::list()) if (e.orig == a + "/ä b#.txt") tr = e.path; OK(!tr.isEmpty()); wait(o.restore({tr})); OK(get(a + "/ä b#.txt") == "t"); OK(!QFile::exists(Trash::info(tr)));
    // archives
    for (const char* f : {"zip", "7z", "tar.gz", "tar.zst"}) { wait(o.compress({a + "/dir", a + "/p"}, "arc", f)); const QString ar = a + "/arc." + f; OK(QFile::exists(ar)); wait(o.extract(ar, b)); OK(get(b + "/arc/dir/sub/deep.bin") == big); OK(get(b + "/arc/p") == "P"); wait(o.erase({b + "/arc"})); OK(!QFile::exists(b + "/arc")); }
    wait(o.compress({a + "/p"}, "sec", "zip", "pw")); wait(o.extract(a + "/sec.zip", b)); OK(errs.value(0).startsWith("PASSWORD:")); OK(!QFile::exists(b + "/p")); wait(o.extract(a + "/sec.zip", b, "pw")); OK(get(b + "/p") == "P");
    // erase follows no links
    ::symlink((a + "/dir").toUtf8(), (b + "/tolink").toUtf8()); wait(o.erase({b + "/tolink"})); OK(get(a + "/dir/fresh") == "f"); OK(!QFileInfo(b + "/tolink").isSymLink());
    // cancelling leaves nothing half-done
    { QFile f(a + "/huge"); if (f.open(QIODevice::WriteOnly)) f.resize(0); const QByteArray m(1 << 20, 'z'); for (int i = 0; i < 300; i++) f.write(m); }
    { Job* j = o.copy({a + "/huge"}, shm.path()); QTimer::singleShot(15, j, &Job::cancel); wait(j); OK(count(shm.path()) == 0 || get(shm.path() + "/huge").size() == 300 << 20); }
    const QString nf = o.makeFolder(a, "untitled folder", {a + "/p", a + "/q"}); OK(get(nf + "/p") == "P"); o.undo(); OK(get(a + "/p") == "P"); OK(!QFile::exists(nf));
    int parts = 0; for (const QString& d : {a, b, shm.path()}) parts += QDir(d).entryList({".cove-*"}, QDir::AllEntries | QDir::Hidden).size(); OK(parts == 0);
    printf("%d passed, %d failed\n", good, bad);
    return bad;
}
