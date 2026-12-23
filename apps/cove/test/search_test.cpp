// rice-cove-search-test FOLDER: the search filters against a folder of known files (see cases)
#include "../dirmodel.h"
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QGuiApplication>
#include <cstdio>
int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);
    const QString d = argv[1];
    const QVector<QPair<QString, QStringList>> cases{
        {"kind:image", {"beach.jpg", "hills.PNG", "old.webp", "zz last.jpg"}}, {"kind:image modified:week", {"beach.jpg", "hills.PNG", "zz last.jpg"}}, {"kind:image size:>1mb", {"beach.jpg"}},
        {"invoice kind:pdf", {"invoice.pdf", "invoice old.pdf"}}, {"kind:pdf modified:yesterday", {"invoice.pdf"}}, {"size:>10mb", {"song.mp3"}}, {"kind:folder", {"Trip", "Work", "deep"}},
        {"budget in:contents", {"notes.txt", "code.py", "README"}}, {"budget kind:code in:contents", {"code.py"}}, {"ext:docx", {"plan.docx"}}, {"kind:doc", {"plan.docx"}}, {"in:contents", {}},
        {"size:<1mb kind:pdf", {"invoice old.pdf"}}, {"kind:nonsense", {}}, {"tag:red", {"old.webp"}}, {"tag:red hills", {}}, {"modified:month n55", {}}, {"n559", {"n559.dat", "n5590.dat", "n5591.dat", "n5592.dat", "n5593.dat", "n5594.dat", "n5595.dat", "n5596.dat", "n5597.dat", "n5598.dat", "n5599.dat"}}};
    int bad = 0;
    DirModel m;
    const auto run = [&](const std::function<void()>& f) {
        QEventLoop l;
        QObject::connect(&m, &DirModel::loaded, &l, &QEventLoop::quit);
        QTimer::singleShot(3000, &l, &QEventLoop::quit);
        QElapsedTimer t; t.start(); f(); if (m.loading()) l.exec();
        return t.elapsed();
    };
    const auto names = [&] { QStringList g; for (int i = 0; i < m.count(); i++) g << m.get(i)["name"].toString(); g.sort(); return g; };
    for (auto [q, want] : cases) {
        const auto ms = run([&] { m.setPath("search:" + d + "?" + q); });
        want.sort();
        const bool ok = names() == want;
        bad += !ok;
        printf("%s %4lldms  %s  → %s\n", ok ? "ok  " : "FAIL", (long long)ms, qPrintable(q), qPrintable(names().mid(0, 6).join(", ")));
    }
    run([&] { m.setPath("search:" + d + "?kind:image"); });
    int resets = 0;
    QObject::connect(&m, &DirModel::modelReset, [&] { resets++; });
    QFile::remove(d + "/new.jpg");
    { QFile f(d + "/new.jpg"); (void)f.open(QIODevice::WriteOnly); }
    run([&] { m.refresh(); });
    const bool ok = m.count() == 5 && resets == 0;
    bad += !ok;
    printf("%s refresh finds a new file without clearing the list: %d files, %d resets\n", ok ? "ok  " : "FAIL", m.count(), resets);
    QFile::remove(d + "/new.jpg");
    return bad;
}
