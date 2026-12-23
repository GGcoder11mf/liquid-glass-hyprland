#include "os.h"
#include "portal.h"
#include "thumbs.h"
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include "watchdog.h"
#include <QTimer>
#include <QUrl>
#include <QtQml/qqmlextensionplugin.h>
#include <cstdio>
Q_IMPORT_QML_PLUGIN(KitPlugin)

// "Show in folder" from browsers and other apps
class FileManager1 : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.FileManager1")
  public:
    using QObject::QObject;
  public slots:
    void ShowFolders(const QStringList& u, const QString&) { for (const auto& x : u) go({QUrl(x).toLocalFile()}); }
    void ShowItems(const QStringList& u, const QString&) { QStringList a{"--select"}; for (const auto& x : u) a << QUrl(x).toLocalFile(); go(a); }
    void ShowItemProperties(const QStringList& u, const QString&) { QStringList a{"--info"}; for (const auto& x : u) a << QUrl(x).toLocalFile(); go(a); }
  private:
    void go(const QStringList& a) { emit Os::instance()->command(a, QDir::homePath()); }
};

#include <QTimer>
#include <QWindow>
#include <malloc.h>

int main(int argc, char** argv) {
    QStringList args;
    for (int i = 1; i < argc; i++) args << QString::fromLocal8Bit(argv[i]);
    if (args.contains("--help") || args.contains("-h")) {
        puts("rice-cove [PATH…] [--new-window] [--select FILE…] [--info FILE…] [--search TEXT] [--daemon] [--quit]");
        return 0;
    }
    QCoreApplication::setApplicationName("cove");
    if (Os::forward("cove", args) || args.contains("--quit")) return 0;           // a running Cove opens the window
    const bool daemon = args.contains("--daemon");

    qputenv("QT_QPA_PLATFORMTHEME", "");                                          // the kit draws everything itself
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName("cove");
    QGuiApplication::setApplicationDisplayName("Files");
    QGuiApplication::setDesktopFileName("rice.cove");
    QGuiApplication::setQuitOnLastWindowClosed(!daemon);
    QIcon::setThemeSearchPaths({QDir::homePath() + "/.local/share/icons", "/usr/share/icons", "/usr/share/pixmaps"});
    QIcon::setThemeName(QDir(QDir::homePath() + "/.local/share/icons/WhiteSur").exists() ? "WhiteSur" : "breeze");
    QIcon::setFallbackSearchPaths({"/usr/share/pixmaps"});
    QQuickStyle::setStyle("Basic");
    Os::instance()->listen("cove");

    auto bus = QDBusConnection::sessionBus();
    FileManager1 fm;
    bus.registerObject("/org/freedesktop/FileManager1", &fm, QDBusConnection::ExportAllSlots);
    bus.interface()->registerService("org.freedesktop.FileManager1", QDBusConnectionInterface::QueueService, QDBusConnectionInterface::AllowReplacement);

    QQmlApplicationEngine e;
    e.addImageProvider("thumb", new ThumbProvider);
    e.addImageProvider("icon", new IconProvider);
    e.loadFromModule("Cove", "Root");
    if (e.rootObjects().isEmpty()) return 1;
    // It stays running, so the next window opens at once; but the thumbnails and lists of closed windows go back to the system
    QTimer tidy;
    tidy.setSingleShot(true);
    tidy.setInterval(2500);
    QObject::connect(&tidy, &QTimer::timeout, &e, [&e] {
        for (const auto* w : QGuiApplication::allWindows()) if (w->isVisible()) return;
        e.collectGarbage();
        malloc_trim(0);
    });
    QObject::connect(&app, &QGuiApplication::lastWindowClosed, &tidy, qOverload<>(&QTimer::start));
    Watchdog::start(daemon);
    FilePortal::instance()->start();                                               // file dialogs of other apps
    emit Os::instance()->command(args, QDir::currentPath());
    return app.exec();
}
#include "main.moc"
