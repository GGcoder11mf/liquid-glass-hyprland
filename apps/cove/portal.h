#pragma once
// File dialogs for other apps: the FileChooser backend of xdg-desktop-portal. Firefox, Chromium, Electron, GTK, Qt and Flatpak
// apps ask the portal, the portal asks us, Picker.qml answers.
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QHash>
#include <QQmlEngine>
#include <QObject>
#include <QVariantMap>
#include <QWindow>
#include <QtQml/qqmlregistration.h>

struct FilterRule { uint kind = 0; QString what; };                 // 0 glob, 1 MIME type
struct Filter { QString name; QList<FilterRule> rules; };
struct ChoiceOption { QString id, label; };
struct Choice { QString id, label; QList<ChoiceOption> options; QString value; };
struct Chosen { QString id, value; };
Q_DECLARE_METATYPE(FilterRule)
Q_DECLARE_METATYPE(Filter)
Q_DECLARE_METATYPE(ChoiceOption)
Q_DECLARE_METATYPE(Choice)
Q_DECLARE_METATYPE(Chosen)

class FilePortal : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
  public:
    static FilePortal* instance();
    static FilePortal* create(QQmlEngine*, QJSEngine* e) { QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership); Q_UNUSED(e) return instance(); }
    void start();
    void ask(const QString& kind, const QDBusObjectPath& handle, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m);
    void drop(const QString& handle);
    // paths empty = cancelled. filter: index in the request's list; choices: {id: value}
    Q_INVOKABLE void reply(const QString& id, const QStringList& paths, int filter = -1, const QVariantMap& choices = {});
    Q_INVOKABLE void attach(QWindow* w, const QString& parent);      // stay on top of the window that asked
  signals:
    void request(const QVariantMap& r);
    void closed(const QString& id);

  private:
    explicit FilePortal(QObject* p) : QObject(p) {}
    struct Open { QDBusMessage msg; QList<Filter> filters; bool save; QObject* handle; };
    QHash<QString, Open> m_open;
};
