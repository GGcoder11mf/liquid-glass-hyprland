#include "vault.h"
#include <QClipboard>
#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMessageAuthenticationCode>
#include <QMimeData>
#include <QNetworkReply>
#include <QPointer>
#include <QProcess>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QTimer>
#include <QUrlQuery>
#include <QUuid>
#include <QtConcurrent>
#include <QtEndian>
#include <QtQml/qqmlengine.h>
#include <pwd.h>
#include <security/pam_appl.h>
#include <unistd.h>
using namespace Qt::StringLiterals;

// ── the keyring ──
struct SystemRing : Ring {
    static QByteArray tool(const QStringList& a, const QByteArray& in = {}, bool err = false, int* code = nullptr) {
        QProcess p; if (err) p.setProcessChannelMode(QProcess::MergedChannels);
        p.start("secret-tool", a); if (!p.waitForStarted(2000)) { if (code) *code = 127; return {}; }
        p.write(in); p.closeWriteChannel(); p.waitForFinished(60000);                     // the keyring may ask to be unlocked
        if (code) *code = p.exitStatus() == QProcess::NormalExit ? p.exitCode() : 1;
        return p.readAll();
    }
    static QStringList flat(const Attrs& a) { QStringList l; for (const auto& [k, v] : a) l << k << v; return l; }
    QVector<Item> find(const QString& app) override {
        QVector<Item> r;
        for (const auto& l : QString::fromUtf8(tool({"search", "--all", "--unlock", "application", app}, {}, true)).split('\n')) {
            if (l.startsWith("[/")) { r << Item(); continue; }
            const int i = l.indexOf(" = "); if (r.isEmpty() || i <= 0) continue;
            const auto k = l.left(i); if (k == "secret") r.last().secret = l.mid(i + 3); else if (k.startsWith("attribute.")) r.last().a[k.mid(10)] = l.mid(i + 3);
        }
        return r;
    }
    bool put(const QString& label, const Attrs& a, const QString& s) override { int c = 0; tool(QStringList{"store", "--label", label} + flat(a), s.toUtf8(), false, &c); return c == 0; }
    void drop(const Attrs& a) override { tool(QStringList{"clear"} + flat(a)); }
};
struct FileRing : Ring {
    QString path;
    explicit FileRing(const QString& p) : path(p) {}
    QJsonArray all() const { QFile f(path); return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).array() : QJsonArray(); }
    void write(const QJsonArray& l) const { QFile f(path); if (f.open(QIODevice::WriteOnly)) f.write(QJsonDocument(l).toJson()); }
    static bool fits(const QJsonObject& o, const Attrs& a) { for (const auto& [k, v] : a) if (o["a"][k].toString() != v) return false; return true; }
    QVector<Item> find(const QString& app) override {
        QVector<Item> r; for (const auto& v : all()) { const auto o = v.toObject(); if (!fits(o, {{"application", app}})) continue; Item i; const auto a = o["a"].toObject(); for (auto k = a.begin(); k != a.end(); ++k) i.a[k.key()] = k->toString(); i.secret = o["s"].toString(); r << i; }
        return r;
    }
    bool put(const QString&, const Attrs& a, const QString& s) override { drop(a); auto l = all(); QJsonObject o, x; for (const auto& [k, v] : a) x[k] = v; o["a"] = x; o["s"] = s; l << o; write(l); return true; }
    void drop(const Attrs& a) override { QJsonArray l; for (const auto& v : all()) if (!fits(v.toObject(), a)) l << v; write(l); }
};
std::shared_ptr<Ring> Ring::make() {
    if (qEnvironmentVariableIsSet("MACOS_TEST")) return std::make_shared<FileRing>(qEnvironmentVariable("MACOS_STATE", "/tmp") + "/test-keyring.json");
    return std::make_shared<SystemRing>();
}

// ── the account's password ──
static int answer(int n, const pam_message** m, pam_response** r, void* pw) {
    auto* a = static_cast<pam_response*>(calloc(n, sizeof(pam_response))); if (!a) return PAM_BUF_ERR;
    for (int i = 0; i < n; i++) if (m[i]->msg_style == PAM_PROMPT_ECHO_OFF) a[i].resp = strdup(static_cast<const char*>(pw));
    *r = a; return PAM_SUCCESS;
}
static bool right(const QByteArray& pw) {
    // its own rule: the account's password and nothing else, so mistakes here never count towards locking the account
    QTemporaryDir d; QFile f(d.filePath("passwords")); if (!f.open(QIODevice::WriteOnly)) return false;
    f.write("auth required pam_unix.so\naccount required pam_permit.so\n"); f.close();
    const passwd* u = getpwuid(getuid()); if (!u) return false;
    const pam_conv c{answer, const_cast<char*>(pw.constData())}; pam_handle_t* h = nullptr;
    if (pam_start_confdir("passwords", u->pw_name, &c, d.path().toLocal8Bit().constData(), &h) != PAM_SUCCESS) return false;
    const int r = pam_authenticate(h, 0); pam_end(h, r); return r == PAM_SUCCESS;
}

Vault::Vault(QObject* p) : QObject(p), m_ring(Ring::make()) {
    m_pool.setMaxThreadCount(1);
    QDBusConnection::systemBus().connect("org.freedesktop.login1", "", "org.freedesktop.login1.Session", "Lock", this, SLOT(lock()));
}
Vault::~Vault() { m_pool.waitForDone(); if (!m_copied.isEmpty() && qApp && QGuiApplication::clipboard()->text() == m_copied) QGuiApplication::clipboard()->clear(); }
void Vault::later(std::function<void()> work, std::function<void()> done, bool aside) {
    m_busy++; emit busyChanged();
    QtConcurrent::run(aside ? QThreadPool::globalInstance() : &m_pool, std::move(work)).then(this, [this, done] { m_busy--; emit busyChanged(); if (done) done(); });
}
void Vault::unlock(const QString& pw) {
    auto ok = std::make_shared<bool>(false); const bool test = qEnvironmentVariableIsSet("MACOS_TEST");         // then there are only made-up entries (Ring::make)
    later([ok, pw, test] { *ok = test ? pw == "test" : right(pw.toUtf8()); }, [this, ok] { if (*ok) { m_locked = false; emit lockedChanged(); reload(); } else emit refused("That is not your password."); });
}
void Vault::lock() { if (m_locked) return; m_locked = true; m_gen++; m_items.clear(); m_wifi.clear(); m_leaked.clear(); emit itemsChanged(); emit networksChanged(); emit lockedChanged(); }

// ── entries ──
QString Vault::originOf(const QString& site) {
    const auto s = site.trimmed(); if (s.isEmpty() || s.contains(' ')) return {};
    const QUrl u(s.contains("://") ? s : "https://" + s); if (u.host().isEmpty() || !(u.host().contains('.') || u.host() == "localhost") || !u.scheme().startsWith("http")) return {};
    return u.scheme() + "://" + u.host().toLower() + (u.port() > 0 && u.port() != (u.scheme() == "https" ? 443 : 80) ? ":" + QString::number(u.port()) : "");
}
static QString nameOf(const QString& origin) {
    auto h = QUrl(origin).host(); for (const char* p : {"www.", "accounts.", "login.", "auth.", "m.", "signin.", "account.", "id."}) if (h.startsWith(QLatin1String(p)) && h.count('.') > 1) { h = h.mid(qstrlen(p)); break; }
    auto n = h.section('.', 0, 0); const auto parts = h.split('.'); if (parts.size() > 2 && !(parts.size() == 3 && parts[1].size() <= 3)) n = parts[parts.size() - 2];
    static const QHash<QString, QString> known{{"github", "GitHub"}, {"gitlab", "GitLab"}, {"youtube", "YouTube"}, {"linkedin", "LinkedIn"}, {"paypal", "PayPal"}, {"steampowered", "Steam"}, {"steamcommunity", "Steam"}, {"irctc", "IRCTC"}, {"icloud", "iCloud"}, {"ebay", "eBay"}, {"whatsapp", "WhatsApp"}, {"chatgpt", "ChatGPT"}, {"openai", "OpenAI"}, {"stackoverflow", "Stack Overflow"}, {"primevideo", "Prime Video"}, {"wordpress", "WordPress"}, {"tiktok", "TikTok"}, {"hdfcbank", "HDFC Bank"}, {"icicibank", "ICICI Bank"}, {"onlinesbi", "SBI"}, {"phonepe", "PhonePe"}, {"epicgames", "Epic Games"}, {"soundcloud", "SoundCloud"}, {"x", "X"}, {"imdb", "IMDb"}, {"ea", "EA"}, {"proton", "Proton"}, {"live", "Microsoft"}, {"microsoftonline", "Microsoft"}};
    if (known.contains(n)) return known[n];
    if (!n.isEmpty()) n[0] = n[0].toUpper(); return n.isEmpty() ? origin : n;
}
int Vault::at(const QString& id) const { for (int i = 0; i < m_items.size(); i++) if (m_items[i].toMap()["id"].toString() == id) return i; return -1; }
static QString hash(const QString& pw) { return QString::fromLatin1(QCryptographicHash::hash(pw.toUtf8(), QCryptographicHash::Sha1).toHex().toUpper()); }
void Vault::show(QVariantList l) {
    QHash<QString, int> n; for (const auto& v : l) { const auto m = v.toMap(); if (!m["deleted"].toLongLong() && !m["pass"].toString().isEmpty()) n[m["pass"].toString()]++; }
    for (auto& v : l) {
        auto m = v.toMap(); const auto pw = m["pass"].toString(), o = m["origin"].toString();
        m["host"] = QUrl(o).host(); m["name"] = m["title"].toString().isEmpty() ? (o.isEmpty() ? m["user"].toString() : nameOf(o)) : m["title"].toString();
        m["strength"] = pw.isEmpty() ? 2 : strength(pw); m["reused"] = pw.isEmpty() ? 0 : qMax(0, n.value(pw) - 1); m["leaked"] = pw.isEmpty() ? 0 : m_leaked.value(hash(pw)); v = m;
    }
    std::stable_sort(l.begin(), l.end(), [](const QVariant& a, const QVariant& b) { const auto x = a.toMap(), y = b.toMap(); const int c = x["name"].toString().localeAwareCompare(y["name"].toString()); return c ? c < 0 : x["user"].toString() < y["user"].toString(); });
    m_items = l; emit itemsChanged();
}
static const Ring::Attrs web(const QVariantMap& m) { return {{"application", "ripple"}, {"origin", m["origin"].toString()}, {"username", m["user"].toString()}}; }
static const Ring::Attrs own(const QVariantMap& m) { return {{"application", "rice-passwords"}, {"id", m["id"].toString()}}; }
void Vault::reload() {
    auto out = std::make_shared<QVariantList>(); auto ring = m_ring; const int gen = m_gen;
    later([out, ring] {
        QHash<QString, QString> w; QStringList order;
        for (const auto& i : ring->find("ripple")) if (i.a.contains("origin") && !i.secret.isEmpty()) { const auto k = i.a["origin"] + "\n" + i.a["username"]; if (!w.contains(k)) order << k; w[k] = i.secret; }
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        for (const auto& i : ring->find("rice-passwords")) {
            auto m = QJsonDocument::fromJson(i.secret.toUtf8()).object().toVariantMap(); if (m.isEmpty()) continue; m["id"] = i.a["id"];
            const auto k = m["origin"].toString() + "\n" + m["user"].toString(); const auto del = m["deleted"].toLongLong();
            if (del && now - del > 30LL * 86400000) { ring->drop(own(m)); continue; }
            if (!del && !m["origin"].toString().isEmpty()) {
                if (w.contains(k)) { if (w[k] != m["pass"].toString()) { auto h = m["history"].toList(); h.prepend(QVariantMap{{"pass", m["pass"]}, {"until", now}}); m["history"] = h.mid(0, 10); m["pass"] = w[k]; m["modified"] = now; } order.removeAll(k); }        // changed in the browser
                else if (!m["pass"].toString().isEmpty()) { ring->drop(own(m)); continue; }                          // deleted in the browser
            }
            *out << m;
        }
        for (const auto& k : order) *out << QVariantMap{{"id", "web:" + k}, {"origin", k.section('\n', 0, 0)}, {"user", k.section('\n', 1)}, {"pass", w[k]}};
    }, [this, out, gen] { if (!m_locked && gen == m_gen) show(*out); });
}
static QString pack(QVariantMap m) { for (const char* k : {"id", "host", "name", "strength", "reused", "leaked"}) m.remove(k); return QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(m)).toJson(QJsonDocument::Compact)); }
void Vault::store(const QVariantMap& m, const QVariantMap& old) {
    auto ring = m_ring; auto ok = std::make_shared<bool>(true);
    later([=] {
        const bool gone = m["deleted"].toLongLong() > 0, site = !m["origin"].toString().isEmpty();
        *ok = ring->put("Passwords: " + m["name"].toString(), own(m), pack(m));
        if (!*ok) return;                                                                                            // nothing is taken away before the new one is safe
        if (site && !gone && !m["pass"].toString().isEmpty()) *ok = ring->put("Ripple: " + m["user"].toString() + " on " + QUrl(m["origin"].toString()).host(), web(m), m["pass"].toString());
        if (*ok && !old["origin"].toString().isEmpty() && (gone || old["origin"] != m["origin"] || old["user"] != m["user"] || m["pass"].toString().isEmpty())) ring->drop(web(old));
    }, [this, ok] { if (!*ok) { emit say("The keyring did not take it. Nothing was changed."); reload(); } });
}
QString Vault::save(const QVariantMap& in) {
    const int i = at(in["id"].toString()); const auto old = i >= 0 ? m_items[i].toMap() : QVariantMap(); auto m = old; const qint64 now = QDateTime::currentMSecsSinceEpoch();
    for (auto k = in.begin(); k != in.end(); ++k) m[k.key()] = k.value();
    if (m.contains("site")) { m["origin"] = originOf(m["site"].toString()); m.remove("site"); }
    if (m["id"].toString().isEmpty() || m["id"].toString().startsWith("web:")) m["id"] = QUuid::createUuid().toString(QUuid::WithoutBraces);
    if (!m.contains("created")) m["created"] = i >= 0 ? 0 : now;
    if (i >= 0 && old["pass"] != m["pass"] && !old["pass"].toString().isEmpty()) { auto h = m["history"].toList(); h.prepend(QVariantMap{{"pass", old["pass"]}, {"until", now}}); m["history"] = h.mid(0, 10); }
    m["modified"] = now; auto l = m_items; if (i >= 0) l[i] = m; else l << m;
    show(l); store(m_items[at(m["id"].toString())].toMap(), old); return m["id"].toString();
}
void Vault::remove(const QString& id) { if (at(id) >= 0) { const auto t = m_items[at(id)].toMap()["modified"]; save({{"id", id}, {"deleted", QDateTime::currentMSecsSinceEpoch()}, {"modified", t}}); } }
void Vault::restore(const QString& id) {
    const int i = at(id); if (i < 0) return; const auto m = m_items[i].toMap();
    for (const auto& v : std::as_const(m_items)) { const auto o = v.toMap(); if (!o["deleted"].toLongLong() && !m["origin"].toString().isEmpty() && o["origin"] == m["origin"] && o["user"] == m["user"]) { emit say("There is a newer password for this account. Delete that one first."); return; } }
    save({{"id", id}, {"deleted", 0}});
}
void Vault::erase(const QString& id) { const int i = at(id); if (i < 0) return; const auto m = m_items[i].toMap(); auto l = m_items; l.removeAt(i); show(l); auto ring = m_ring; later([ring, m] { ring->drop(own(m)); }); }

// ── verification codes (RFC 6238) ──
static QByteArray base32(const QString& s) {
    QByteArray r; quint32 b = 0; int n = 0;
    for (const QChar c : s.toUpper()) { const int v = c >= 'A' && c <= 'Z' ? c.unicode() - 'A' : c >= '2' && c <= '7' ? c.unicode() - '2' + 26 : -1; if (v < 0) { if (c == '=' || c == ' ' || c == '-') continue; return {}; } b = (b << 5) | v; n += 5; if (n >= 8) { n -= 8; r += char((b >> n) & 0xff); } }
    return r;
}
QString Vault::cleanOtp(const QString& t0) const {
    const auto t = t0.trimmed(); if (t.isEmpty()) return {};
    if (t.startsWith("otpauth://totp/", Qt::CaseInsensitive)) return base32(QUrlQuery(QUrl(t)).queryItemValue("secret")).isEmpty() ? QString() : t;
    auto k = t; k.remove(' ').remove('-'); return base32(k).size() >= 5 ? "otpauth://totp/?secret=" + k.toUpper() : QString();
}
QVariantMap Vault::code(const QString& otp) const {
    const QUrlQuery q(QUrl(otp.trimmed())); const auto key = base32(q.queryItemValue("secret")); if (key.isEmpty()) return {{"error", true}};
    const auto alg = q.queryItemValue("algorithm").toUpper(); int per = q.queryItemValue("period").toInt(), dig = q.queryItemValue("digits").toInt(); if (per < 5 || per > 600) per = 30; if (dig < 6 || dig > 8) dig = 6;
    const qint64 now = QDateTime::currentMSecsSinceEpoch(); const quint64 c = qToBigEndian(quint64(now / 1000 / per));
    const auto h = QMessageAuthenticationCode::hash(QByteArray(reinterpret_cast<const char*>(&c), 8), key, alg == "SHA256" ? QCryptographicHash::Sha256 : alg == "SHA512" ? QCryptographicHash::Sha512 : QCryptographicHash::Sha1);
    const int o = h.back() & 15; const quint32 v = qFromBigEndian<quint32>(h.constData() + o) & 0x7fffffff; quint32 m = 1; for (int i = 0; i < dig; i++) m *= 10;
    return {{"code", QString::number(v % m).rightJustified(dig, '0')}, {"left", per - (now % (per * 1000LL)) / 1000.0}, {"period", per}};
}
void Vault::scan() {
    auto out = std::make_shared<QString>();
    later([out] { QProcess p; p.start("sh", {"-c", "grim - | zbarimg -q --raw -Sdisable -Sqrcode.enable -"}); p.waitForFinished(15000); for (const auto& l : QString::fromUtf8(p.readAllStandardOutput()).split('\n')) if (l.startsWith("otpauth://")) *out = l.trimmed(); },
        [this, out] { if (out->isEmpty()) emit say("No code to scan on the screen. Show the website's QR code beside this window and try again."); else emit scanned(*out); }, true);
}

// ── making and judging ──
QString Vault::generate(int kind) const {
    auto* g = QRandomGenerator::system(); const auto pick = [g](const QString& s) { return s[g->bounded(int(s.size()))]; };
    if (kind == 0) {                                                                 // like Apple's: syllables, one capital, one digit
        const QString c = "bcdfghjkmnpqrstvwxz", v = "aeiouy"; QString r; for (int i = 0; i < 18; i++) r += pick(i % 3 == 1 ? v : c);
        const int up = g->bounded(18); r[up] = r[up].toUpper(); int d; do d = (g->bounded(6)) * 3 + (g->bounded(2) ? 2 : 0); while (d == up); r[d] = QChar('0' + g->bounded(10));
        return r.left(6) + "-" + r.mid(6, 6) + "-" + r.mid(12);
    }
    const QString l = "abcdefghijkmnopqrstuvwxyz", u = "ABCDEFGHJKLMNPQRSTUVWXYZ", d = "23456789", s = "!#$%&*+-=?@_"; const QString all = l + u + d + (kind == 2 ? s : QString());
    QString r; const int n = 20; for (;;) { r.clear(); for (int i = 0; i < n; i++) r += pick(all); const auto has = [&r](const QString& x) { for (const QChar q : r) if (x.contains(q)) return true; return false; }; if (has(l) && has(u) && has(d) && (kind != 2 || has(s))) return r; }
}
int Vault::strength(const QString& p) const {
    static const QStringList common{"password", "qwerty", "123456", "letmein", "welcome", "admin", "iloveyou", "monkey", "dragon", "abc123", "football", "sunshine", "princess", "master", "asdfgh", "zxcvbn", "india", "pass@"};
    auto low = p.toLower(); QString plain = low; plain.replace('0', 'o').replace('1', 'i').replace('3', 'e').replace('4', 'a').replace('@', 'a').replace('$', 's').replace('5', 's');
    double lost = 0; for (const auto& c : common) if (low.contains(c) || plain.contains(c)) { lost = c.size() - 1; break; }
    int same = 0; for (int i = 1; i < p.size(); i++) { const int s = p[i].unicode() - p[i - 1].unicode(); if (s == 0 || s == 1 || s == -1) same++; }
    int set = 0; if (p.contains(QRegularExpression("[a-z]"))) set += 26; if (p.contains(QRegularExpression("[A-Z]"))) set += 26; if (p.contains(QRegularExpression("[0-9]"))) set += 10; if (p.contains(QRegularExpression("[^a-zA-Z0-9]"))) set += 20;
    const double bits = qMax(0.0, p.size() - lost - same * 0.7) * std::log2(qMax(2, set)); return bits < 40 ? 0 : bits < 62 ? 1 : 2;
}
void Vault::copy(const QString& text, bool secret) {
    auto* d = new QMimeData; d->setText(text); if (secret) d->setData("x-kde-passwordManagerHint", "secret");
    QGuiApplication::clipboard()->setMimeData(d); if (!secret) return;
    m_copied = text; QTimer::singleShot(90000, this, [this, text] { if (m_copied == text) { if (QGuiApplication::clipboard()->text() == text) QGuiApplication::clipboard()->clear(); m_copied.clear(); } });
}
void Vault::leaks() {
    if (m_left > 0) return;
    QSet<QString> h; for (const auto& v : std::as_const(m_items)) if (const auto m = v.toMap(); !m["deleted"].toLongLong() && !m["pass"].toString().isEmpty()) h << hash(m["pass"].toString());
    if (h.isEmpty()) return;
    QHash<QString, QStringList> by; for (const auto& x : h) by[x.left(5)] << x.mid(5);
    m_left = by.size(); emit busyChanged(); auto bad = std::make_shared<int>(0); const int gen = m_gen; auto keys = std::make_shared<QStringList>(by.keys()); auto next = std::make_shared<std::function<void()>>();
    *next = [=, this] {
        if (keys->isEmpty()) return; const auto k = keys->takeFirst();
        QNetworkRequest q(QUrl("https://api.pwnedpasswords.com/range/" + k)); q.setRawHeader("Add-Padding", "true"); q.setRawHeader("User-Agent", "password-check"); q.setTransferTimeout(15000);
        auto* r = m_net.get(q);
        connect(r, &QNetworkReply::finished, this, [=, this] {
            r->deleteLater();
            if (r->error() != QNetworkReply::NoError) ++*bad;
            else if (gen == m_gen) for (const auto& l : QString::fromLatin1(r->readAll()).split('\n')) { const auto s = l.section(':', 0, 0).trimmed(); if (by[k].contains(s)) m_leaked[k + s] = l.section(':', 1).trimmed().toInt(); }
            if (--m_left == 0) { *next = {}; emit busyChanged(); if (gen == m_gen) { show(m_items); emit say(*bad ? "Some passwords could not be checked. Is the internet there?" : m_leaked.isEmpty() ? "None of your passwords is in a known leak." : ""); } }
            else if (*next) (*next)();
        });
    };
    for (int i = qMin(6, int(by.size())); i > 0; i--) (*next)();
}

// ── moving in and out ──
QVector<QStringList> Vault::csv(const QString& t) {
    QVector<QStringList> r; QStringList row; QString c; bool q = false;
    for (int i = 0; i < t.size(); i++) {
        const QChar x = t[i];
        if (q) { if (x == '"') { if (i + 1 < t.size() && t[i + 1] == '"') { c += x; i++; } else q = false; } else c += x; }
        else if (x == '"' && c.isEmpty()) q = true; else if (x == ',') { row << c; c.clear(); }
        else if (x == '\n' || x == '\r') { if (x == '\r' && i + 1 < t.size() && t[i + 1] == '\n') i++; row << c; c.clear(); if (row.size() > 1 || !row[0].isEmpty()) r << row; row.clear(); }
        else c += x;
    }
    if (!c.isEmpty() || !row.isEmpty()) { row << c; r << row; }
    return r;
}
void Vault::importCsv(const QString& path) {
    QFile f(path); if (!f.open(QIODevice::ReadOnly) || f.size() > 32 << 20) { emit say("The file cannot be read."); return; }
    auto text = QString::fromUtf8(f.readAll()); if (text.startsWith(QChar(0xfeff))) text.remove(0, 1);
    const auto rows = csv(text); if (rows.size() < 2) { emit say("There are no passwords in this file."); return; }
    const auto col = [&](const QStringList& names) { for (const auto& n : names) for (int i = 0; i < rows[0].size(); i++) if (rows[0][i].trimmed().toLower() == n) return i; return -1; };
    const int cu = col({"url", "website", "login_uri", "origin", "web site", "uri"}), cn = col({"username", "login_username", "user", "login name", "email"}), cp = col({"password", "login_password"}), ct = col({"title", "name", "account"}), cc = col({"notes", "note", "comments", "extra"}), co = col({"otpauth", "totp", "login_totp", "otp"});
    if (cp < 0) { emit say("This file has no column named “password”. Export as CSV from the other app or browser."); return; }
    QHash<QString, QString> have; for (const auto& v : std::as_const(m_items)) if (const auto m = v.toMap(); !m["deleted"].toLongLong()) have[m["origin"].toString() + "\n" + (m["origin"].toString().isEmpty() ? m["name"].toString() + "\n" : QString()) + m["user"].toString()] = m["pass"].toString();
    int added = 0, same = 0, kept = 0; auto l = m_items; const qint64 now = QDateTime::currentMSecsSinceEpoch(); QVector<QVariantMap> fresh;
    for (int i = 1; i < rows.size(); i++) {
        const auto g = [&](int c) { return c >= 0 ? rows[i].value(c) : QString(); };
        const auto origin = originOf(g(cu)), user = g(cn), pass = g(cp), otp = cleanOtp(g(co)); auto title = g(ct).trimmed(); if (pass.isEmpty() && otp.isEmpty()) continue; if (pass.contains('\n')) continue;
        if (!origin.isEmpty() && (title.contains(QUrl(origin).host()) || title.compare(nameOf(origin), Qt::CaseInsensitive) == 0)) title.clear();
        if (origin.isEmpty() && title.isEmpty()) title = g(cu).isEmpty() ? user : g(cu);
        const auto k = origin + "\n" + (origin.isEmpty() ? title + "\n" : QString()) + user; if (have.contains(k)) { (have[k] == pass ? same : kept)++; continue; } have[k] = pass;
        QVariantMap m{{"id", QUuid::createUuid().toString(QUuid::WithoutBraces)}, {"origin", origin}, {"user", user}, {"pass", pass}, {"title", title}, {"notes", g(cc)}, {"otp", otp}, {"created", now}, {"modified", now}}; l << m; fresh << m; added++;
    }
    show(l); for (const auto& m : fresh) store(m_items[at(m["id"].toString())].toMap(), {});
    QString s = added == 1 ? u"1 password was added."_s : QString("%1 passwords were added.").arg(added); if (same) s += QString(" %1 were already here.").arg(same); if (kept) s += QString(" %1 differ from yours; yours were kept.").arg(kept);
    emit say(s + (added ? " The file itself is not protected: delete it when you are done." : ""));
}
bool Vault::exportCsv(const QString& path) const {
    QSaveFile f(path); if (!f.open(QIODevice::WriteOnly)) return false; f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    const auto q = [](QString s) { return "\"" + s.replace("\"", "\"\"") + "\""; }; QString o = "Title,URL,Username,Password,Notes,OTPAuth\n";
    for (const auto& v : m_items) { const auto m = v.toMap(); if (m["deleted"].toLongLong()) continue; o += q(m["name"].toString()) + "," + q(m["origin"].toString()) + "," + q(m["user"].toString()) + "," + q(m["pass"].toString()) + "," + q(m["notes"].toString()) + "," + q(m["otp"].toString()) + "\n"; }
    f.write(o.toUtf8()); return f.commit();
}

// ── Wi-Fi: NetworkManager keeps those ──
void Vault::wifi() {
    auto out = std::make_shared<QVariantList>();
    later([out] { QProcess p; p.start("nmcli", {"-t", "-e", "no", "-f", "TYPE,ACTIVE,NAME", "connection", "show"}); p.waitForFinished(5000); for (const auto& l : QString::fromUtf8(p.readAllStandardOutput()).split('\n')) if (l.startsWith("802-11-wireless:")) *out << QVariantMap{{"active", l.section(':', 1, 1) == "yes"}, {"name", l.section(':', 2)}}; },
        [this, out] { if (!m_locked) { m_wifi = *out; emit networksChanged(); } }, true);
}
void Vault::wifiPassword(const QString& name, const QJSValue& cb) {
    auto out = std::make_shared<QString>();
    later([out, name] { QProcess p; p.start("nmcli", {"-s", "-g", "802-11-wireless-security.psk", "connection", "show", "id", name}); p.waitForFinished(60000); *out = QString::fromUtf8(p.readAllStandardOutput()).trimmed(); }, [out, cb] { if (cb.isCallable()) cb.call({*out}); }, true);
}
