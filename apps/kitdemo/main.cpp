#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QtQml/qqmlextensionplugin.h>
Q_IMPORT_QML_PLUGIN(KitPlugin)
int main(int c, char** v) { QGuiApplication a(c, v); QGuiApplication::setDesktopFileName("rice.kitdemo"); QQmlApplicationEngine e; e.loadFromModule("KitDemo", "Main"); return e.rootObjects().isEmpty() ? 1 : a.exec(); }
