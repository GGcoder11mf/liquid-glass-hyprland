#pragma once
#include <QHash>
#include <QObject>
#include <QReadWriteLock>
#include <QSet>
#include <QUrl>
#include <QVector>
#include <QWebEngineUrlRequestInterceptor>
#include <atomic>
// Ad and tracker blocker for EasyList-style filter lists (Adblock Plus syntax: network rules, exceptions, element hiding)
class Blocker : public QWebEngineUrlRequestInterceptor {
    Q_OBJECT
  public:
    enum Type { Script = 1, Image = 2, Css = 4, Xhr = 8, Frame = 16, Media = 32, Font = 64, Ping = 128, Socket = 256, Object = 512, Other = 1024, Popup = 2048, All = 0x7ff };
    explicit Blocker(QObject* p = nullptr) : QWebEngineUrlRequestInterceptor(p) {}
    void interceptRequest(QWebEngineUrlRequestInfo&) override;
    bool match(const QByteArray& url, const QString& host, const QString& site, int type) const;
    int  parse(const QVector<QByteArray>& lists);                 // off the main thread; swaps in when ready
    QStringList hide(const QString& host, const QStringList& idsAndClasses) const;
    void setOff(const QStringList& sites) { QWriteLocker l(&lock); off = QSet<QString>(sites.begin(), sites.end()); }
    void plain(const QString& h) { QWriteLocker l(&lock); http << h; }
    // Google's sign-in page refuses every browser built on Qt WebEngine ("This browser or app may not be secure").
    // On that one host Ripple says it is Firefox, as qutebrowser does (qutebrowser issue 5182).
    static bool google(const QString& host) { return host == "accounts.google.com"; }
    static QByteArray firefox() { return "Mozilla/5.0 (X11; Linux x86_64; rv:153.0) Gecko/20100101 Firefox/153.0"; }      // current ESR
    std::atomic<bool> enabled{true}, httpsOnly{false}, gpc{true};
  signals:
    void blocked(const QUrl& page);
  private:
    struct Rule { QVector<QByteArray> parts; bool start = false, end = false, domain = false; int types = All; qint8 third = 0; QStringList in, notIn; };
    struct Index { QSet<QByteArray> hosts; QHash<QByteArray, QVector<Rule>> byToken; QVector<Rule> rest; };
    struct Data { Index block, allow, important; QHash<QByteArray, QStringList> generic; QStringList always; QSet<QByteArray> never; QHash<QString, QStringList> site, siteOff; };
    static bool test(const Rule&, const QByteArray& url, int hostAt, int hostEnd, const QString& site, int type, bool third);
    static bool any(const Index&, const QByteArray& url, const QByteArray& host, int hostAt, int hostEnd, const QString& site, int type, bool third);
    static void add(Data&, const QByteArray& line);
    mutable QReadWriteLock lock;
    std::shared_ptr<const Data> data;
    QSet<QString> off, http;
};
QString siteOf(const QString& host);                              // example.co.uk of a.b.example.co.uk
