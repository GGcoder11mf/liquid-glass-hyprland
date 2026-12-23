#pragma once
#include <QDBusConnection>
#include <QJSValue>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class Fs : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QVariantList places READ places CONSTANT)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(bool trashFull READ trashFull NOTIFY trashChanged)
  public:
    explicit Fs(QObject* p = nullptr);
    QVariantList places() const;
    QVariantList devices() const { return m_devices; }
    bool         trashFull() const { return m_full; }

    Q_INVOKABLE bool        exists(const QString& p) const;
    Q_INVOKABLE bool        isDir(const QString& p) const;
    Q_INVOKABLE QString     expand(const QString& p, const QString& cwd) const;        // ~, .., relative, file://
    Q_INVOKABLE QStringList complete(const QString& typed, const QString& cwd) const;  // folders for the path field
    Q_INVOKABLE QString     iconFor(const QString& path) const;
    Q_INVOKABLE QVariantMap stat(const QString& path) const;
    Q_INVOKABLE void        open(const QStringList& paths);
    Q_INVOKABLE void        openWith(const QString& desktopId, const QStringList& paths);
    Q_INVOKABLE void        appsFor(const QString& mime, const QJSValue& cb);          // [{id,name,icon,isDefault}]
    Q_INVOKABLE void        allApps(const QJSValue& cb);
    Q_INVOKABLE void        setDefaultApp(const QString& mime, const QString& id);
    Q_INVOKABLE void        terminal(const QString& dir);
    Q_INVOKABLE void        mount(const QString& dev, const QJSValue& cb);             // cb(path, error)
    Q_INVOKABLE void        eject(const QString& dev, const QJSValue& cb);
    Q_INVOKABLE void        setTags(const QStringList& paths, const QString& tag, bool on);
    Q_INVOKABLE bool        setLook(const QStringList& paths, const QString& look);
    Q_INVOKABLE void        clearTags(const QStringList& paths);
    // slow answers arrive in the callback
    Q_INVOKABLE void        folderSize(const QStringList& paths, const QJSValue& cb);  // cb(bytes, files, folders)
    Q_INVOKABLE void        checksum(const QString& path, const QString& algo, const QJSValue& cb);
    Q_INVOKABLE void        media(const QString& path, const QString& kind, const QJSValue& cb);   // [{k,v}]
    Q_INVOKABLE void        head(const QString& path, int bytes, const QJSValue& cb);  // text, truncated
    Q_INVOKABLE void        listArchive(const QString& path, const QJSValue& cb);
    Q_INVOKABLE QString     chmod(const QStringList& paths, int mode, bool deep);
    Q_INVOKABLE QStringList templates() const;
    Q_INVOKABLE bool        isDefaultManager() const;
    Q_INVOKABLE void        makeDefaultManager(bool on);
    Q_INVOKABLE void        remember(const QString& path);                             // recent files
  signals:
    void devicesChanged();
    void trashChanged();
  private slots:
    void refresh() { m_soon.start(); }
  private:
    void load();
    QVariantList m_devices;
    bool         m_full = false;
    QTimer       m_soon;
};
