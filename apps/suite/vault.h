#pragma once
#include <QJSValue>
#include <QNetworkAccessManager>
#include <QObject>
#include <QThreadPool>
#include <QVariant>
#include <QtQml/qqmlregistration.h>
#include <functional>
#include <memory>

// Where the secrets are. The system keyring; in the test session a plain file with made-up entries, so that no test can reach the real one.
struct Ring {
    using Attrs = QList<std::pair<QString, QString>>;
    struct Item { QMap<QString, QString> a; QString secret; };
    virtual ~Ring() = default;
    virtual QVector<Item> find(const QString& application) = 0;
    virtual bool put(const QString& label, const Attrs& a, const QString& secret) = 0;
    virtual void drop(const Attrs& a) = 0;
    static std::shared_ptr<Ring> make();
};

// Passwords. A login for a website is kept exactly where the browser keeps it (application=ripple, origin, username), so both always
// agree; what the browser has no place for (name, notes, code, older passwords) is one more keyring item (application=rice-passwords, id).
class Vault : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockedChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool checking READ checking NOTIFY busyChanged)
    Q_PROPERTY(QVariantList networks MEMBER m_wifi NOTIFY networksChanged)
  public:
    explicit Vault(QObject* p = nullptr);
    ~Vault() override;
    QVariantList items() const { return m_items; }
    bool locked() const { return m_locked; }
    bool busy() const { return m_busy > 0; }
    bool checking() const { return m_left > 0; }
    Q_INVOKABLE void unlock(const QString& password);
    Q_INVOKABLE void lock();
    Q_INVOKABLE void reload();
    Q_INVOKABLE QString save(const QVariantMap& item);             // returns its id
    Q_INVOKABLE void remove(const QString& id);                    // to Recently Deleted, for 30 days
    Q_INVOKABLE void restore(const QString& id);
    Q_INVOKABLE void erase(const QString& id);
    Q_INVOKABLE QVariantMap code(const QString& otp) const;        // { code, left, period } or { error }
    Q_INVOKABLE QString cleanOtp(const QString& text) const;       // a key or an otpauth link as an otpauth link; "" if it is neither
    Q_INVOKABLE QString generate(int kind) const;                  // 0 easy to type, 1 letters and digits, 2 with signs
    Q_INVOKABLE int strength(const QString& pass) const;           // 0 weak, 1 fair, 2 strong
    Q_INVOKABLE void copy(const QString& text, bool secret);       // a secret leaves the clipboard after 90 s and stays out of its history
    Q_INVOKABLE void scan();                                       // a QR code on the screen → scanned
    Q_INVOKABLE void leaks();                                      // asks haveibeenpwned.com with 5 of 40 digits of each password's hash
    Q_INVOKABLE void importCsv(const QString& path);
    Q_INVOKABLE bool exportCsv(const QString& path) const;
    Q_INVOKABLE void wifi();
    Q_INVOKABLE void wifiPassword(const QString& name, const QJSValue& cb);
    static QVector<QStringList> csv(const QString& text);
    static QString originOf(const QString& site);
  signals:
    void itemsChanged();
    void lockedChanged();
    void busyChanged();
    void networksChanged();
    void refused(const QString& why);
    void scanned(const QString& otp);
    void say(const QString& text);
  private:
    void later(std::function<void()> work, std::function<void()> done = {}, bool aside = false);      // aside: not waiting for the keyring
    void store(const QVariantMap& it, const QVariantMap& old);
    int at(const QString& id) const;
    void show(QVariantList l);
    std::shared_ptr<Ring> m_ring;
    QThreadPool m_pool;                                             // one thread: the keyring gets its orders in order
    QNetworkAccessManager m_net;
    QVariantList m_items, m_wifi;
    QHash<QString, int> m_leaked;                                   // hash → times seen
    QString m_copied;
    int m_busy = 0, m_left = 0, m_gen = 0;
    bool m_locked = true;
};
