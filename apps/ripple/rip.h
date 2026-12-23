#pragma once
#include "blocker.h"
#include <QJSValue>
#include <QQmlEngine>
#include <QNetworkAccessManager>
#include <QSqlDatabase>
#include <QTimer>
#include "os.h"
#include <QVariant>
#include <QtQml/qqmlregistration.h>
#include <QtWebEngineQuick/qquickwebengineprofile.h>
// Everything Ripple remembers: history, bookmarks, session, passwords (in the system keyring), filter lists
class Rip : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(int zapCount MEMBER m_zaps NOTIFY zapsChanged)
    Q_PROPERTY(QString firefox READ firefox CONSTANT)
    Q_PROPERTY(QQuickWebEngineProfile* profile READ profile CONSTANT)
    Q_PROPERTY(QQuickWebEngineProfile* secret READ secret CONSTANT)
    Q_PROPERTY(QVariantList bookmarks READ bookmarks NOTIFY bookmarksChanged)
    Q_PROPERTY(bool blocking READ blocking WRITE setBlocking NOTIFY blockingChanged)
    Q_PROPERTY(QStringList allowed READ allowed NOTIFY blockingChanged)
    Q_PROPERTY(int filterCount MEMBER m_filters NOTIFY blockingChanged)
    Q_PROPERTY(bool httpsOnly READ httpsOnly WRITE setHttpsOnly NOTIFY blockingChanged)
    Q_PROPERTY(QVariantList extensions READ extensions NOTIFY extensionsChanged)
    Q_PROPERTY(QVariantList importable READ importable CONSTANT)
  public:
    static QString firefox() { return QString::fromLatin1(Blocker::firefox()); }
    explicit Rip(QObject* p);
    static Rip* instance();
    static Rip* create(QQmlEngine*, QJSEngine*);
    QQuickWebEngineProfile* profile() const { return m_profile; }
    QQuickWebEngineProfile* secret();
    QVariantList bookmarks() const { return m_marks; }
    bool blocking() const { return m_block.enabled; }
    void setBlocking(bool);
    bool httpsOnly() const { return m_block.httpsOnly; }
    void setHttpsOnly(bool);
    QStringList allowed() const { return m_allowed; }
    QVariantList extensions() const;
    QVariantList importable() const;

    Q_INVOKABLE void visit(const QUrl& url, const QString& title, const QUrl& icon);
    Q_INVOKABLE QVariantList history(const QString& q, int limit, int offset = 0) const;     // [{url,title,icon,time,visits}]
    Q_INVOKABLE QVariantList top(int n) const;
    Q_INVOKABLE QVariantList match(const QString& typed, int n) const;                       // address bar: history + bookmarks, best first
    Q_INVOKABLE void forget(const QString& url);
    Q_INVOKABLE void forgetTop(const QString& host);
    Q_INVOKABLE void clearHistory(int hours);                                                // 0 = everything
    Q_INVOKABLE void clearData();                                                            // cookies + cache

    Q_INVOKABLE void bookmark(const QString& url, const QString& title, const QString& icon, const QString& folder);
    Q_INVOKABLE void unbookmark(const QString& url);
    Q_INVOKABLE QVariantMap bookmarkOf(const QString& url) const;
    Q_INVOKABLE void moveBookmark(int from, int to);

    Q_INVOKABLE QUrl resolve(const QString& typed, const QString& engine) const;             // address, or a search
    Q_INVOKABLE void suggest(const QString& typed, const QJSValue& cb);
    Q_INVOKABLE void toggleSite(const QString& host);                                        // blocker on/off for one site
    Q_INVOKABLE bool siteAllowed(const QString& host) const { return m_allowed.contains(siteOf(host)); }
    Q_INVOKABLE bool blocksPopup(const QUrl& url, const QUrl& page) const { return m_block.enabled && m_block.match(url.toEncoded(), url.host(), page.host(), Blocker::Popup); }
    Q_INVOKABLE QStringList hide(const QString& host, const QStringList& names) const { return m_block.hide(host, names); }
    Q_INVOKABLE void updateFilters(bool force);

    Q_INVOKABLE void passwords(const QString& origin, const QJSValue& cb) const;             // [{user,pass}]
    Q_INVOKABLE void savePassword(const QString& origin, const QString& user, const QString& pass);
    Q_INVOKABLE void removePassword(const QString& origin, const QString& user);
    Q_INVOKABLE void allPasswords(const QJSValue& cb) const;                                 // [{origin,user}] without secrets
    Q_INVOKABLE QString import(const QString& id);                                           // bookmarks + history of another browser
    Q_INVOKABLE void addExtension(const QString& path);
    Q_INVOKABLE void toggleExtension(const QString& id, bool on);
    Q_INVOKABLE void removeExtension(const QString& id);
    Q_INVOKABLE void makeDefault();
    Q_INVOKABLE bool isDefault() const;
    Q_INVOKABLE void makeDepth(const QString& image);                                        // answers with depthReady; the model runs in its own process and exits
    Q_INVOKABLE QString wallpapers() const;
    Q_INVOKABLE QStringList zaps(const QString& host) const { return Os::instance()->setting("zaps", QVariantMap()).toMap().value(siteOf(host)).toStringList(); }      // elements hidden by hand
    Q_INVOKABLE void zap(const QString& host, const QString& sel) { auto m = Os::instance()->setting("zaps", QVariantMap()).toMap(); auto l = m.value(siteOf(host)).toStringList(); if (!l.contains(sel)) l << sel; m[siteOf(host)] = l; Os::instance()->setSetting("zaps", m); m_zaps++; emit zapsChanged(); }
    Q_INVOKABLE void unzap(const QString& host) { auto m = Os::instance()->setting("zaps", QVariantMap()).toMap(); m.remove(siteOf(host)); Os::instance()->setSetting("zaps", m); m_zaps++; emit zapsChanged(); }
    Q_INVOKABLE QString shotPath(const QString& title) const;
    Q_INVOKABLE bool saveUrl(const QString& path, const QByteArray& data) const;
    Q_INVOKABLE QString site(const QString& host) const { return siteOf(host); }
    Q_INVOKABLE QString uniqueDownload(const QString& dir, const QString& name) const;
    Q_INVOKABLE void setDark(bool dark);
    Q_INVOKABLE void allowHttp(const QString& host) { m_block.plain(host); }                  // until Ripple quits
    QVariantList extensionScripts() const;
    Q_INVOKABLE QVariantList scripts() const;                                                // the user's own .user.js files
  signals:
    void zapsChanged();
    void depthReady(const QString& image, const QString& map, const QVariantMap& info);      // empty map: it failed
    void bookmarksChanged();
    void blockingChanged();
    void extensionsChanged();
    void historyChanged();
    void blocked(const QUrl& page);
    void say(const QString& message);
  private:
    int m_zaps = 0;
    void setup(QQuickWebEngineProfile*);
    void saveMarks();
    void loadFilters();
    QQuickWebEngineProfile *m_profile = nullptr, *m_secret = nullptr;
    Blocker               m_block;
    QStringList           m_allowed;
    QVariantList          m_marks;
    int                   m_filters = 0;
    QString               m_dir;
    QSqlDatabase          m_db;
    QNetworkAccessManager m_net;
};
