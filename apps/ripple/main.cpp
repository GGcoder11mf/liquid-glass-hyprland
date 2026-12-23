#include "os.h"
#include "rip.h"
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QtQml/qqmlextensionplugin.h>
#include <QtWebEngineQuick/qtwebenginequickglobal.h>
#include <cstdio>
Q_IMPORT_QML_PLUGIN(KitPlugin)
int main(int argc, char** argv) {
    QStringList args;
    for (int i = 1; i < argc; i++) args << QString::fromLocal8Bit(argv[i]);
    if (args.contains("--help") || args.contains("-h")) { puts("rice-ripple [ADDRESS…] [--new-window] [--private] [--add-extension FILE]"); return 0; }
    if (Os::forward("ripple", args)) return 0;
    qputenv("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");                      // file dialogs come from the desktop
    QByteArray flags = qgetenv("QTWEBENGINE_CHROMIUM_FLAGS");
    flags += " --enable-gpu-rasterization --enable-zero-copy --enable-features=OverlayScrollbar,ParallelDownloading,VaapiVideoDecodeLinuxGL --disable-features=PushMessaging";
    qputenv("QTWEBENGINE_CHROMIUM_FLAGS", flags);
    QCoreApplication::setApplicationName("ripple");
    QtWebEngineQuick::initialize();
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationDisplayName("Ripple");
    QGuiApplication::setDesktopFileName("rice.ripple");
    QIcon::setThemeSearchPaths({QDir::homePath() + "/.local/share/icons", "/usr/share/icons"});
    QQuickStyle::setStyle("Basic");
    Os::instance()->listen("ripple");
    QQmlApplicationEngine e;
    e.loadFromModule("Ripple", "Root");
    if (e.rootObjects().isEmpty()) return 1;
    emit Os::instance()->command(args, QDir::currentPath());
    return app.exec();
}
