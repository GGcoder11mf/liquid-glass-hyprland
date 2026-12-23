#include "os.h"
#include "suite.h"
#include "clock.h"
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QtQml/qqmlextensionplugin.h>
Q_IMPORT_QML_PLUGIN(KitPlugin)

struct App { const char *id, *name, *qml; bool single; };
static const App apps[] = {
    {"textedit", "Text Editor", "Editor", true}, {"notes", "Notes", "Notes", true},       {"calculator", "Calculator", "Calculator", true},
    {"clock", "Clock", "Clock", true},           {"calendar", "Calendar", "Calendar", true}, {"preview", "Preview", "Preview", false},
    {"player", "Player", "Player", true},        {"monitor", "Activity Monitor", "Monitor", true}, {"memos", "Voice Memos", "Memos", true},
    {"ring", "Alarm", "Ring", false},
};
int main(int argc, char** argv) {
    QString id = QFileInfo(QString::fromLocal8Bit(argv[0])).fileName().mid(5);         // rice-notes → notes
    int skip = 1;
    if (id == "suite" && argc > 1) { id = argv[1]; skip = 2; }
    QStringList args;
    for (int i = skip; i < argc; i++) args << QString::fromLocal8Bit(argv[i]);
    if (id == "clock" && args.value(0) == "--daemon") return ringerMain(argc, argv);
    if (id == "clock" && args.value(0) == "--stop-timer") { QCoreApplication a(argc, argv); ClockStore().delTimer(args.value(1)); return 0; }     // from the island
    const App* app = nullptr;
    for (const auto& a : apps) if (id == a.id) app = &a;
    if (!app) { fprintf(stderr, "usage: rice-suite APP [files…]\napps:"); for (const auto& a : apps) fprintf(stderr, " %s", a.id); fprintf(stderr, "\n"); return 2; }

    QGuiApplication::setApplicationName("rice-" + id);
    QGuiApplication::setDesktopFileName("rice." + id);
    QGuiApplication a(argc, argv);
    QGuiApplication::setApplicationDisplayName(app->name);
    QQuickStyle::setStyle("Basic");
    Os* os = Os::instance();
    for (auto& s : args) if (!s.startsWith("-") && !s.contains("://") && QFileInfo::exists(s)) s = QFileInfo(s).absoluteFilePath();
    if (app->single && os->forward(id, args)) { Sys().raise("rice." + id); return 0; }
    if (app->single) os->listen(id);
    Sys::argList() = args;
    QQmlApplicationEngine e;
    e.addImageProvider("icon", new IconProvider);
    e.loadFromModule("Suite", app->qml);
    return e.rootObjects().isEmpty() ? 1 : a.exec();
}
