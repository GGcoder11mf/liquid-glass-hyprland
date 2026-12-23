#include "os.h"
#include "suite.h"
#include "clock.h"
#include "calendar.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFileInfo>
#include <QGuiApplication>
#include <QDir>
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
    {"weather", "Weather", "Weather", true}, {"passwords", "Passwords", "Passwords", true}, {"timemachine", "Time Machine", "TimeMachine", true}, {"shortcuts", "Shortcuts", "Shortcuts", true}, {"ask", "Shortcuts", "ShortcutAsk", false}, {"ring", "Alarm", "Ring", false},
};
int main(int argc, char** argv) {
    QString id = QFileInfo(QString::fromLocal8Bit(argv[0])).fileName().mid(5);         // rice-notes → notes
    int skip = 1;
    if (id == "suite" && argc > 1) { id = argv[1]; skip = 2; }
    QStringList args;
    for (int i = skip; i < argc; i++) args << QString::fromLocal8Bit(argv[i]);
    if (id == "clock" && args.value(0) == "--daemon") return ringerMain(argc, argv);
    if (id == "clock" && args.value(0) == "--stop-timer") { QCoreApplication a(argc, argv); ClockStore().delTimer(args.value(1)); return 0; }     // from the island
    if (id == "calendar" && args.value(0) == "--agenda") {        // for the desktop widget: what comes in the next N days, as JSON
        QCoreApplication a(argc, argv);
        QJsonArray l;
        const QDate t = QDate::currentDate();
        for (const auto& v : CalStore().between(QDate(t.year(), t.month(), 1), t.addDays(args.value(1, "31").toInt()))) {
            const auto m = v.toMap(); QJsonObject o;
            for (const char* k : {"title", "color", "place"}) o[k] = m[k].toString();
            o["start"] = double(m["start"].toDateTime().toMSecsSinceEpoch()); o["end"] = double(m["end"].toDateTime().toMSecsSinceEpoch()); o["allDay"] = m["allDay"].toBool(); l << o;
        }
        puts(QJsonDocument(l).toJson(QJsonDocument::Compact).constData()); return 0;
    }
    if (id == "calendar" && args.value(0) == "--add") {           // from Spotlight: one event as JSON, times in ms
        QCoreApplication a(argc, argv);
        auto m = QJsonDocument::fromJson(args.value(1).toUtf8()).object().toVariantMap(); CalStore st;
        for (const char* k : {"start", "end"}) m[k] = QDateTime::fromMSecsSinceEpoch(qint64(m[k].toDouble()));
        const auto cals = st.calendars(); const QString want = Os::instance()->setting("cal", "").toString(); QString cal = cals.isEmpty() ? "Home" : cals[0].toMap()["name"].toString();
        for (const auto& c : cals) if (c.toMap()["name"] == want) cal = want;
        m["cal"] = cal; if (!m.contains("alarms")) m["alarms"] = QVariantList{}; if (!m.contains("byDay")) m["byDay"] = QVariantList{};
        puts(st.put(m).toUtf8().constData()); return 0;
    }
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
    QIcon::setThemeName(QDir(QDir::homePath() + "/.local/share/icons/WhiteSur").exists() ? "WhiteSur" : "breeze"); QIcon::setFallbackSearchPaths({"/usr/share/pixmaps"});
    e.addImageProvider("icon", new IconProvider);
    e.loadFromModule("Suite", app->qml);
    return e.rootObjects().isEmpty() ? 1 : a.exec();
}
