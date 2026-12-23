#pragma once
// System glue for the rice's own apps: live theme from System Settings, Hyprland window control,
// single instance with commands, clipboard, opening files.
#include <QJSValue>
#include <QObject>
#include <QPointF>
#include <QVariantMap>
#include <QFileSystemWatcher>
#include <QLocalServer>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

class Os : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QVariantMap prefs READ prefs NOTIFY prefsChanged)
    Q_PROPERTY(QString home READ home CONSTANT)
    Q_PROPERTY(QString rice READ rice CONSTANT)          // where the rice itself is
    Q_PROPERTY(QString user READ user CONSTANT)
  public:
    explicit Os(QObject* parent);          // no default constructor: QML must use create(), the shared instance
    static Os* instance();
    static Os* create(QQmlEngine*, QJSEngine*);

    QVariantMap prefs() const { return m_prefs; }
    QString     home() const;
    QString rice() const;
    QString     user() const;

    // windows (Hyprland)
    Q_INVOKABLE void minimize();
    Q_INVOKABLE void zoom();
    Q_INVOKABLE void fullscreen();
    Q_INVOKABLE void placePopup(QObject* window, int x, int y, int w = 1, int h = 1, bool beside = false);
    Q_INVOKABLE QPointF pointer() const { return m_at; }     // in the window that got the last pointer event
    Q_INVOKABLE void shell(const QStringList& ipc);          // qs ipc call … of the desktop shell
    static QByteArray hypr(const QByteArray& cmd);           // hyprctl over its socket (no process)

    Q_INVOKABLE void run(const QString& program, const QStringList& args = {}, const QString& dir = {});
    Q_INVOKABLE void job(const QStringList& cmd, const QJSValue& done);      // done(ok, output, error)
    Q_INVOKABLE void feed(const QStringList& cmd, const QString& input, const QJSValue& done = {});      // the same, with something on its standard input
    Q_INVOKABLE bool feedNow(const QStringList& cmd, const QString& input);                             // waits for it: for the last save before the window goes
    Q_INVOKABLE QVariantList shortcuts() const;      // [{ id, name, icon, files: it works with what it is given }]
    Q_INVOKABLE void topics(const QString& lines, const QJSValue& done);                          // scripts/topics.py: what pages are about
    Q_INVOKABLE void quick(const QString& action, const QStringList& files, const QJSValue& done);      // scripts/quick.sh
    Q_INVOKABLE void open(const QString& pathOrUrl);         // default app
    Q_INVOKABLE void notify(const QString& title, const QString& body, const QString& icon = {});
    Q_INVOKABLE void copyText(const QString& text);
    Q_INVOKABLE QString pasteText() const;
    Q_INVOKABLE QString bytes(double n) const;
    Q_INVOKABLE QVariant setting(const QString& key, const QVariant& def = {}) const;
    Q_INVOKABLE void setSetting(const QString& key, const QVariant& v);

    // single instance: true = another one is running and got the arguments
    static bool forward(const QString& app, const QStringList& args);
    void listen(const QString& app);

  signals:
    void prefsChanged();
    void command(const QStringList& args, const QString& cwd);

  protected:
    bool eventFilter(QObject* o, QEvent* e) override;

  private:
    QPointF m_at;
    void load();
    QVariantMap        m_prefs;
    QFileSystemWatcher m_watch;
    QTimer             m_reload;
    QString            m_file;
    QLocalServer       m_server;
};
