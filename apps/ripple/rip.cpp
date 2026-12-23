#include "rip.h"
#include "os.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QProcess>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QStyleHints>
#include <QTemporaryDir>
#include <QUrlQuery>
#include <QCryptographicHash>
#include <QFileInfo>
#include <QWebEngineClientHints>
#include <QWebEngineCookieStore>
#include <QtConcurrent>

Rip* Rip::instance() { static Rip* r = new Rip(qApp); return r; }
Rip* Rip::create(QQmlEngine*, QJSEngine*) { QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership); return instance(); }

Rip::Rip(QObject* p) : QObject(p) {
    m_dir = QDir(qEnvironmentVariable("MACOS_STATE", QDir::homePath() + "/.local/share/macos-rice")).filePath("ripple");
    QDir().mkpath(m_dir);
    QFile(m_dir).setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    m_db = QSqlDatabase::addDatabase("QSQLITE", "ripple");
    m_db.setDatabaseName(m_dir + "/history.sqlite");
    if (m_db.open()) {
        QSqlQuery q(m_db);
        q.exec("PRAGMA journal_mode=WAL");
        q.exec("PRAGMA synchronous=NORMAL");
        q.exec("CREATE TABLE IF NOT EXISTS pages(url TEXT PRIMARY KEY, title TEXT, icon TEXT, host TEXT, visits INTEGER, last INTEGER)");
        q.exec("CREATE INDEX IF NOT EXISTS pages_last ON pages(last)");
        q.exec("CREATE INDEX IF NOT EXISTS pages_host ON pages(host)");
        q.exec("CREATE TABLE IF NOT EXISTS hidden(host TEXT PRIMARY KEY)");
    }
    QFile f(m_dir + "/bookmarks.json");
    if (f.open(QIODevice::ReadOnly)) m_marks = QJsonDocument::fromJson(f.readAll()).array().toVariantList();
    auto* os = Os::instance();
    m_block.enabled = os->setting("blocking", true).toBool();
    m_block.httpsOnly = os->setting("httpsOnly", true).toBool();
    m_allowed = os->setting("allowed", QStringList()).toStringList();
    m_block.setOff(m_allowed);
    connect(&m_block, &Blocker::blocked, this, &Rip::blocked, Qt::QueuedConnection);
    m_profile = new QQuickWebEngineProfile("ripple", this);
    m_profile->setPersistentStoragePath(m_dir + "/profile");
    m_profile->setCachePath(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/ripple");
    m_profile->setPersistentPermissionsPolicy(QQuickWebEngineProfile::PersistentPermissionsPolicy::StoreOnDisk);
    m_profile->setPushServiceEnabled(false);
    setup(m_profile);
    loadFilters();
    QTimer::singleShot(4000, this, [this] { updateFilters(false); });
}
void Rip::setup(QQuickWebEngineProfile* p) {
    QString ua = p->httpUserAgent();
    ua.remove(QRegularExpression(" ?QtWebEngine/[\\d.]+"));                     // some sites turn unknown browsers away
    p->setHttpUserAgent(ua);
    p->setUrlRequestInterceptor(&m_block);
    p->setHttpAcceptLanguage(QLocale().bcp47Name() + ",en;q=0.8");
    if (const QString d = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation); !d.isEmpty()) p->setDownloadPath(d);
}
QQuickWebEngineProfile* Rip::secret() {
    if (!m_secret) { m_secret = new QQuickWebEngineProfile(this); m_secret->setOffTheRecord(true); setup(m_secret); }
    return m_secret;
}
void Rip::setDark(bool d) { QGuiApplication::styleHints()->setColorScheme(d ? Qt::ColorScheme::Dark : Qt::ColorScheme::Light); }

// ── history ──
void Rip::visit(const QUrl& u, const QString& title, const QUrl& icon) {
    if (u.scheme() != "http" && u.scheme() != "https") return;
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO pages VALUES(?,?,?,?,1,?) ON CONFLICT(url) DO UPDATE SET title=CASE WHEN excluded.title<>'' THEN excluded.title ELSE title END, icon=CASE WHEN excluded.icon<>'' THEN excluded.icon ELSE icon END, visits=visits+(excluded.last-last>30), last=excluded.last");
    q.addBindValue(u.toString()); q.addBindValue(title); q.addBindValue(icon.toString()); q.addBindValue(u.host()); q.addBindValue(QDateTime::currentSecsSinceEpoch());
    q.exec();
}
static QVariantList rows(QSqlQuery& q) {
    QVariantList r;
    while (q.next()) r << QVariantMap{{"url", q.value(0)}, {"title", q.value(1)}, {"icon", q.value(2)}, {"time", QDateTime::fromSecsSinceEpoch(q.value(3).toLongLong())}, {"visits", q.value(4)}};
    return r;
}
static QString like(QString s) { s.replace('\\', "\\\\").replace('%', "\\%").replace('_', "\\_"); return "%" + s + "%"; }
QVariantList Rip::history(const QString& t, int n, int off) const {
    QSqlQuery q(m_db);
    QString w;
    const auto words = t.split(' ', Qt::SkipEmptyParts);
    for (int i = 0; i < words.size(); i++) w += QString(i ? " AND " : " WHERE ") + "(url LIKE ? ESCAPE '\\' OR title LIKE ? ESCAPE '\\')";
    q.prepare("SELECT url,title,icon,last,visits FROM pages" + w + " ORDER BY last DESC LIMIT ? OFFSET ?");
    for (const auto& x : words) { q.addBindValue(like(x)); q.addBindValue(like(x)); }
    q.addBindValue(n); q.addBindValue(off);
    q.exec();
    return rows(q);
}
QVariantList Rip::top(int n) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT min(url),title,max(icon),max(last),sum(visits) v,host FROM pages WHERE host NOT IN (SELECT host FROM hidden) GROUP BY host HAVING v>1 ORDER BY v*1.0/(1+(?-max(last))/604800) DESC LIMIT ?");
    q.addBindValue(QDateTime::currentSecsSinceEpoch()); q.addBindValue(n);
    q.exec();
    QVariantList r;
    while (q.next()) r << QVariantMap{{"url", QUrl(q.value(0).toString()).scheme() + "://" + q.value(5).toString()}, {"title", q.value(5).toString().remove(QRegularExpression("^www\\."))}, {"icon", q.value(2)}, {"host", q.value(5)}};
    return r;
}
QVariantList Rip::match(const QString& t, int n) const {
    QVariantList out;
    QStringList  seen;
    const QString s = t.trimmed();
    if (s.isEmpty()) return out;
    for (const auto& v : m_marks) { const auto m = v.toMap(); if (m["url"].toString().contains(s, Qt::CaseInsensitive) || m["title"].toString().contains(s, Qt::CaseInsensitive)) { auto x = m; x["mark"] = true; out << x; seen << m["url"].toString(); if (out.size() >= 3) break; } }
    QSqlQuery q(m_db);
    QString w;
    const auto words = s.split(' ', Qt::SkipEmptyParts);
    for (int i = 0; i < words.size(); i++) w += QString(i ? " AND " : "") + "(url LIKE ? ESCAPE '\\' OR title LIKE ? ESCAPE '\\')";
    q.prepare("SELECT url,title,icon,last,visits FROM pages WHERE " + w + " ORDER BY (host LIKE ? ESCAPE '\\' OR host LIKE ? ESCAPE '\\') DESC, visits*1.0/(1+(?-last)/604800) DESC LIMIT ?");
    for (const auto& x : words) { q.addBindValue(like(x)); q.addBindValue(like(x)); }
    q.addBindValue(like(s).mid(1)); q.addBindValue("www." + like(s).mid(1));
    q.addBindValue(QDateTime::currentSecsSinceEpoch()); q.addBindValue(n + 3);
    q.exec();
    for (const auto& v : rows(q)) if (!seen.contains(v.toMap()["url"].toString())) out << v;
    return out.mid(0, n);
}
void Rip::forget(const QString& u) { QSqlQuery q(m_db); q.prepare("DELETE FROM pages WHERE url=?"); q.addBindValue(u); q.exec(); emit historyChanged(); }
void Rip::forgetTop(const QString& h) { QSqlQuery q(m_db); q.prepare("INSERT OR IGNORE INTO hidden VALUES(?)"); q.addBindValue(h); q.exec(); emit historyChanged(); }
void Rip::clearHistory(int hours) {
    QSqlQuery q(m_db);
    q.prepare("DELETE FROM pages WHERE last>=?");
    q.addBindValue(hours ? QDateTime::currentSecsSinceEpoch() - hours * 3600LL : 0);
    q.exec();
    if (!hours) q.exec("VACUUM");
    emit historyChanged();
}
void Rip::clearData() { m_profile->cookieStore()->deleteAllCookies(); m_profile->clearHttpCache(); emit say("Cookies and cached files are gone. You’ll have to sign in again on websites."); }

// ── bookmarks ──
void Rip::saveMarks() {
    QSaveFile f(m_dir + "/bookmarks.json");
    if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(QJsonArray::fromVariantList(m_marks)).toJson()); f.commit(); }
    emit bookmarksChanged();
}
QVariantMap Rip::bookmarkOf(const QString& u) const { for (const auto& v : m_marks) if (v.toMap()["url"] == u) return v.toMap(); return {}; }
void Rip::bookmark(const QString& u, const QString& t, const QString& i, const QString& folder) {
    const QVariantMap m{{"url", u}, {"title", t}, {"icon", i}, {"folder", folder}};
    for (auto& v : m_marks) if (v.toMap()["url"] == u) { v = m; return saveMarks(); }
    m_marks << m;
    saveMarks();
}
void Rip::unbookmark(const QString& u) { m_marks.removeIf([&](const QVariant& v) { return v.toMap()["url"] == u; }); saveMarks(); }
void Rip::moveBookmark(int a, int b) { if (a >= 0 && b >= 0 && a < m_marks.size() && b < m_marks.size()) { m_marks.move(a, b); saveMarks(); } }

// ── address bar ──
QUrl Rip::resolve(const QString& t0, const QString& engine) const {
    const QString t = t0.trimmed();
    if (t.isEmpty()) return {};
    static const QRegularExpression scheme("^[a-z][a-z0-9+.-]*:", QRegularExpression::CaseInsensitiveOption);
    if (scheme.match(t).hasMatch() && !QRegularExpression("^[^/ ]+:\\d+(/|$)").match(t).hasMatch()) { const QString s = QUrl(t).scheme(); if (QStringList{"http", "https", "file", "about", "chrome", "view-source", "data", "blob"}.contains(s)) return QUrl(t); }
    if (t.startsWith('/') && QFile::exists(t)) return QUrl::fromLocalFile(t);
    if (!t.contains(' ')) {
        const QString host = t.section('/', 0, 0).section('?', 0, 0).section(':', 0, 0);
        const bool    local = host == "localhost" || QRegularExpression("^\\d{1,3}(\\.\\d{1,3}){3}$").match(host).hasMatch();
        if (local) return QUrl("http://" + t);
        if (QRegularExpression("^([\\p{L}\\p{N}_-]+\\.)+\\p{L}{2,}$").match(host).hasMatch()) return QUrl("https://" + t);
    }
    QString e = engine.isEmpty() ? "https://www.google.com/search?q=%s" : engine;
    return QUrl(e.replace("%s", QString::fromLatin1(QUrl::toPercentEncoding(t))));
}
void Rip::suggest(const QString& t, const QJSValue& cb) {
    QUrl u("https://duckduckgo.com/ac/");
    QUrlQuery q;
    q.addQueryItem("q", QString::fromLatin1(QUrl::toPercentEncoding(t)));
    q.addQueryItem("type", "list");
    u.setQuery(q);
    QNetworkRequest r(u);
    r.setTransferTimeout(2500);
    auto* n = m_net.get(r);
    connect(n, &QNetworkReply::finished, this, [this, n, cb] {
        n->deleteLater();
        const auto a = QJsonDocument::fromJson(n->readAll()).array();
        QStringList l;
        for (const auto& v : a.at(1).toArray()) l << v.toString();
        if (auto* e = qjsEngine(this); e && cb.isCallable()) cb.call({e->toScriptValue(l)});
    });
}
// ── blocker ──
void Rip::setBlocking(bool v) { m_block.enabled = v; Os::instance()->setSetting("blocking", v); emit blockingChanged(); }
void Rip::setHttpsOnly(bool v) { m_block.httpsOnly = v; Os::instance()->setSetting("httpsOnly", v); emit blockingChanged(); }
void Rip::toggleSite(const QString& h) { const QString s = siteOf(h); if (!m_allowed.removeOne(s)) m_allowed << s; m_block.setOff(m_allowed); Os::instance()->setSetting("allowed", m_allowed); emit blockingChanged(); }
static const QVector<std::pair<const char*, const char*>> LISTS{{"easylist.txt", "https://easylist.to/easylist/easylist.txt"}, {"easyprivacy.txt", "https://easylist.to/easylist/easyprivacy.txt"}, {"cookies.txt", "https://secure.fanboy.co.nz/fanboy-cookiemonster_ubo.txt"}};
void Rip::loadFilters() {
    const QString d = m_dir + "/filters/";
    (void)QtConcurrent::run([this, d] {
        QVector<QByteArray> l;
        for (const auto& [n, u] : LISTS) { QFile f(d + n); if (f.open(QIODevice::ReadOnly)) l << f.readAll(); }
        const int n = l.isEmpty() ? 0 : m_block.parse(l);
        QMetaObject::invokeMethod(this, [this, n] { m_filters = n; emit blockingChanged(); });
    });
}
void Rip::updateFilters(bool force) {
    const QString d = m_dir + "/filters/";
    QDir().mkpath(d);
    auto left = std::make_shared<int>(0);
    for (const auto& [n, u] : LISTS) {
        const QFileInfo i(d + n);
        if (!force && i.exists() && i.lastModified().daysTo(QDateTime::currentDateTime()) < 5) continue;
        ++*left;
        QNetworkRequest r{QUrl(u)};
        r.setTransferTimeout(60000);
        auto* rep = m_net.get(r);
        connect(rep, &QNetworkReply::finished, this, [this, rep, left, p = d + n, force] {
            rep->deleteLater();
            const QByteArray b = rep->readAll();
            if (rep->error() == QNetworkReply::NoError && b.size() > 10000 && b.left(400).contains("Adblock")) { QSaveFile f(p); if (f.open(QIODevice::WriteOnly)) { f.write(b); f.commit(); } }
            if (--*left == 0) { loadFilters(); if (force) emit say("Filter lists are up to date."); }
        });
    }
}
// ── passwords: only ever in the system keyring ──
static QByteArray secretTool(const QStringList& a, const QByteArray& in = {}, bool err = false) {
    QProcess p;
    if (err) p.setProcessChannelMode(QProcess::MergedChannels);
    p.start("secret-tool", a);
    if (!p.waitForStarted(2000)) return {};
    p.write(in);
    p.closeWriteChannel();
    p.waitForFinished(30000);                                                    // the keyring may ask to be unlocked
    return p.readAll();
}
static QVector<QMap<QString, QString>> parse(const QByteArray& out) {
    QVector<QMap<QString, QString>> r;
    for (const auto& l0 : QString::fromUtf8(out).split('\n')) {
        if (l0.startsWith("[/")) { r << QMap<QString, QString>(); continue; }
        if (r.isEmpty()) continue;
        const int i = l0.indexOf(" = ");
        if (i > 0) r.last()[l0.left(i)] = l0.mid(i + 3);
    }
    return r;
}
template <class F> static void later(const QObject* o, const QJSValue& cb, F&& f) {
    QtConcurrent::run(std::forward<F>(f)).then(const_cast<QObject*>(o), [cb, o](const QVariantList& v) { if (auto* e = qjsEngine(o); e && cb.isCallable()) cb.call({e->toScriptValue(v)}); });
}
void Rip::passwords(const QString& origin, const QJSValue& cb) const {
    later(this, cb, [origin] {
        QVariantList r;
        for (const auto& m : parse(secretTool({"search", "--all", "--unlock", "application", "ripple", "origin", origin}, {}, true))) if (!m.value("attribute.username").isNull() && !m.value("secret").isEmpty()) r << QVariantMap{{"user", m["attribute.username"]}, {"pass", m["secret"]}};
        return r;
    });
}
void Rip::allPasswords(const QJSValue& cb) const {
    later(this, cb, [] { QVariantList r; for (const auto& m : parse(secretTool({"search", "--all", "application", "ripple"}, {}, true))) if (m.contains("attribute.origin")) r << QVariantMap{{"origin", m["attribute.origin"]}, {"user", m["attribute.username"]}}; return r; });
}
void Rip::savePassword(const QString& o, const QString& u, const QString& p) { (void)QtConcurrent::run([=] { secretTool({"store", "--label", "Ripple: " + u + " on " + QUrl(o).host(), "application", "ripple", "origin", o, "username", u}, p.toUtf8()); }); }
void Rip::removePassword(const QString& o, const QString& u) { (void)QtConcurrent::run([=] { secretTool({"clear", "application", "ripple", "origin", o, "username", u}); }); }

// ── other browsers ──
QVariantList Rip::importable() const {
    QVariantList r;
    const QString h = QDir::homePath();
    for (const auto& [n, d] : {std::pair{"Zen", h + "/.config/zen"}, {"Zen", h + "/.zen"}, {"Firefox", h + "/.mozilla/firefox"}, {"LibreWolf", h + "/.librewolf"}, {"FireDragon", h + "/.firedragon"}})
        for (const auto& p : QDir(d).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot)) if (QFile::exists(p.filePath() + "/places.sqlite")) r << QVariantMap{{"name", QString("%1 — %2").arg(n, p.fileName().section('.', 1))}, {"id", p.filePath() + "/places.sqlite"}};
    for (const auto& [n, d] : {std::pair{"Chrome", h + "/.config/google-chrome"}, {"Chromium", h + "/.config/chromium"}, {"Brave", h + "/.config/BraveSoftware/Brave-Browser"}})
        if (QFile::exists(d + "/Default/Bookmarks")) r << QVariantMap{{"name", n}, {"id", d + "/Default/Bookmarks"}};
    return r;
}
QString Rip::import(const QString& id) {
    int marks = 0, pages = 0;
    const auto add = [&](const QString& u, const QString& t, const QString& folder) { if (!u.startsWith("http") || !bookmarkOf(u).isEmpty()) return; m_marks << QVariantMap{{"url", u}, {"title", t.isEmpty() ? u : t}, {"icon", ""}, {"folder", folder}}; marks++; };
    if (id.endsWith(".sqlite")) {
        QTemporaryDir t;                                                         // the browser may be running: read a copy
        for (const char* s : {"", "-wal"}) QFile::copy(id + s, t.path() + "/p.sqlite" + s);
        {
            auto db = QSqlDatabase::addDatabase("QSQLITE", "import");
            db.setDatabaseName(t.path() + "/p.sqlite");
            if (!db.open()) return "Couldn’t read that browser’s data.";
            QSqlQuery q(db);
            q.exec("SELECT p.url, b.title, f.title FROM moz_bookmarks b JOIN moz_places p ON p.id=b.fk LEFT JOIN moz_bookmarks f ON f.id=b.parent WHERE b.type=1 ORDER BY b.dateAdded");
            while (q.next()) { QString f = q.value(2).toString(); if (QStringList{"toolbar", "menu", "unfiled", "mobile"}.contains(f)) f.clear(); add(q.value(0).toString(), q.value(1).toString(), f); }
            m_db.transaction();
            q.exec("SELECT url, title, visit_count, last_visit_date/1000000 FROM moz_places WHERE visit_count>0 AND last_visit_date NOT NULL ORDER BY last_visit_date DESC LIMIT 20000");
            QSqlQuery w(m_db);
            w.prepare("INSERT OR IGNORE INTO pages VALUES(?,?,'',?,?,?)");
            while (q.next()) { const QString u = q.value(0).toString(); if (!u.startsWith("http")) continue; w.addBindValue(u); w.addBindValue(q.value(1).toString()); w.addBindValue(QUrl(u).host()); w.addBindValue(q.value(2)); w.addBindValue(q.value(3)); if (w.exec()) pages += w.numRowsAffected(); }
            m_db.commit();
        }
        QSqlDatabase::removeDatabase("import");
    } else {
        QFile f(id);
        if (!f.open(QIODevice::ReadOnly)) return "Couldn’t read that browser’s bookmarks.";
        const auto roots = QJsonDocument::fromJson(f.readAll()).object()["roots"].toObject();
        const std::function<void(const QJsonObject&, const QString&)> walk = [&](const QJsonObject& o, const QString& folder) { if (o["type"] == "url") add(o["url"].toString(), o["name"].toString(), folder); for (const auto& c : o["children"].toArray()) walk(c.toObject(), c.toObject()["type"] == "folder" ? c.toObject()["name"].toString() : folder); };
        for (const auto& k : roots.keys()) walk(roots[k].toObject(), {});
    }
    saveMarks();
    emit historyChanged();
    return QString("Imported %1 bookmarks and %2 pages of history.").arg(marks).arg(pages);
}
QVariantList Rip::scripts() const {
    QVariantList r;
    QDir().mkpath(m_dir + "/scripts");
    for (const auto& i : QDir(m_dir + "/scripts").entryInfoList({"*.js"}, QDir::Files)) { QFile f(i.filePath()); if (f.open(QIODevice::ReadOnly)) r << QVariantMap{{"name", i.fileName()}, {"sourceCode", QString::fromUtf8(f.readAll())}, {"injectionPoint", 1}, {"worldId", 2}}; }
    return r + extensionScripts();
}
// ── extensions ──
// Qt WebEngine 6.11's own extension manager crashes as soon as an extension is enabled, so Ripple runs the page part of
// an extension itself: its content scripts and styles, matched by address, each extension in its own JavaScript world.
// Extensions that need a background page or Chrome's own APIs are listed as such.
static QStringList list(const QJsonValue& v) { QStringList r; for (const auto& x : v.toArray()) r << x.toString(); return r; }
static QString inside(const QString& dir, const QString& rel) {              // a file of the extension, never one outside it
    const QString root = QDir(dir).canonicalPath(), f = QFileInfo(dir + "/" + rel).canonicalFilePath();
    if (root.isEmpty() || !f.startsWith(root + "/")) return {};
    QFile in(f);
    return in.open(QIODevice::ReadOnly) ? QString::fromUtf8(in.readAll()) : QString();
}
static QJsonObject manifest(const QString& dir) { return QJsonDocument::fromJson(inside(dir, "manifest.json").toUtf8()).object(); }
static QString label(const QString& dir, const QJsonObject& m, const char* key) {
    const QString v = m[key].toString();
    if (!v.startsWith("__MSG_")) return v;
    const auto msg = QJsonDocument::fromJson(inside(dir, "_locales/" + m["default_locale"].toString("en") + "/messages.json").toUtf8()).object();
    const QString k = v.mid(6, v.size() - 8);
    for (auto i = msg.begin(); i != msg.end(); ++i) if (!i.key().compare(k, Qt::CaseInsensitive)) return i.value().toObject()["message"].toString();
    return k;
}
QVariantList Rip::extensions() const {
    QVariantList r;
    const auto off = Os::instance()->setting("extensionsOff", QStringList()).toStringList();
    for (const auto& i : QDir(m_dir + "/extensions").entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const auto m = manifest(i.filePath());
        if (m.isEmpty()) continue;
        const bool more = m.contains("background") || m.contains("action") || m.contains("browser_action");
        r << QVariantMap{{"id", i.fileName()}, {"name", label(i.filePath(), m, "name")}, {"on", !off.contains(i.fileName())},
            {"note", !m.contains("content_scripts") ? "Won’t work here: it has no page scripts" : more ? "Page scripts only: its button and background part don’t run" : ""}};
    }
    return r;
}
QVariantList Rip::extensionScripts() const {
    QVariantList r;
    int world = 10;
    for (const auto& e : extensions()) {
        ++world;
        if (!e.toMap()["on"].toBool()) continue;
        const QString dir = m_dir + "/extensions/" + e.toMap()["id"].toString();
        for (const auto& c : manifest(dir)["content_scripts"].toArray()) {
            const auto o = c.toObject();
            QString head = "// ==UserScript==\n", css, js;
            for (const auto& x : list(o["matches"])) head += "// @match " + QString(x).remove('\n') + "\n";
            for (const auto& x : list(o["exclude_matches"])) head += "// @exclude " + QString(x).remove('\n') + "\n";
            head += "// ==/UserScript==\n";
            for (const auto& x : list(o["css"])) css += inside(dir, x) + "\n";
            for (const auto& x : list(o["js"])) js += inside(dir, x) + "\n;\n";
            const QString when = o["run_at"].toString("document_idle");
            const auto add = [&](const QString& src, int point) { r << QVariantMap{{"name", e.toMap()["id"].toString()}, {"sourceCode", head + src}, {"injectionPoint", point}, {"worldId", world}, {"runsOnSubFrames", o["all_frames"].toBool()}}; };
            // 2 = document creation, 1 = document ready, 0 = after loading
            if (!css.trimmed().isEmpty()) {
                const QString lit = QString::fromUtf8(QJsonDocument(QJsonArray{css}).toJson(QJsonDocument::Compact));
                add("(() => { const s = document.createElement('style'); s.textContent = " + lit + "[0]; const put = () => (document.head || document.documentElement).append(s); document.documentElement ? put() : new MutationObserver((_, o) => { if (document.documentElement) { o.disconnect(); put(); } }).observe(document, { childList: true }); })();", 2);
            }
            if (!js.trimmed().isEmpty()) add(js, when == "document_start" ? 2 : when == "document_end" ? 1 : 0);
        }
    }
    return r;
}
void Rip::addExtension(const QString& p) {
    QTemporaryDir tmp;
    QString src = p;
    if (!QFileInfo(p).isDir()) {                                             // .zip, or .crx (a zip behind a short header)
        QProcess x; x.start("bsdtar", {"-xf", p, "-C", tmp.path()});
        if (!x.waitForFinished(20000) || x.exitCode()) { emit say("That file couldn’t be opened as an extension."); return; }
        src = tmp.path();
    }
    if (!QFile::exists(src + "/manifest.json")) {                            // zipped with its folder
        const auto sub = QDir(src).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
        if (sub.size() == 1) src += "/" + sub[0];
    }
    const auto m = manifest(src);
    if (m.isEmpty()) { emit say("There’s no extension in there (manifest.json is missing)."); return; }
    const QString name = label(src, m, "name");
    QString id = name.toLower().replace(QRegularExpression("[^a-z0-9]+"), "-");
    if (id.remove(QRegularExpression("^-|-$")).isEmpty()) id = "extension";
    const QString to = m_dir + "/extensions/" + id;
    QDir().mkpath(m_dir + "/extensions");
    if (QFileInfo(src).canonicalFilePath().startsWith(QDir(m_dir + "/extensions").canonicalPath() + "/")) { emit say(name + " is already added."); return; }
    QDir(to).removeRecursively();                                            // adding it again updates it
    QProcess c; c.start("cp", {"-rT", "--", src, to});
    if (!c.waitForFinished(20000) || c.exitCode()) { emit say("The extension couldn’t be copied."); return; }
    emit extensionsChanged();
    emit say(m.contains("content_scripts") ? "Added " + name + ". Reload a page to see it." : name + " has no page scripts, so it won’t do anything here.");
}
void Rip::toggleExtension(const QString& id, bool on) {
    QStringList l = Os::instance()->setting("extensionsOff", QStringList()).toStringList();
    l.removeAll(id);
    if (!on) l << id;
    Os::instance()->setSetting("extensionsOff", l);
    emit extensionsChanged();
}
void Rip::removeExtension(const QString& id) {
    if (id.isEmpty() || id.contains('/') || id.startsWith('.')) return;
    QDir(m_dir + "/extensions/" + id).removeRecursively();
    emit extensionsChanged();
}

bool Rip::isDefault() const { QProcess p; p.start("xdg-settings", {"get", "default-web-browser"}); p.waitForFinished(3000); return p.readAll().trimmed() == "rice.ripple.desktop"; }
void Rip::makeDefault() { QProcess::startDetached("xdg-settings", {"set", "default-web-browser", "rice.ripple.desktop"}); }
QString Rip::wallpapers() const { const QString d = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + "/Wallpapers"; QDir().mkpath(d); return d; }
void Rip::makeDepth(const QString& image) {
    // the same file names as shell/services/Wall.qml uses, so a wallpaper made here is ready at once on the desktop
    const QString dir = QDir::homePath() + "/.cache/macos-rice/depth2", rice = QDir::homePath() + "/.config/hypr/rices/macos";
    const QByteArray id = QCryptographicHash::hash((image + ":" + QString::number(QFileInfo(image).lastModified().toSecsSinceEpoch())).toUtf8(), QCryptographicHash::Sha1).toHex().left(16);
    const QString map = dir + "/" + id + ".png", json = dir + "/" + id + ".json";
    QDir().mkpath(dir);
    auto done = [=, this] {
        QFile f(json);
        const bool ok = QFile::exists(map) && f.open(QIODevice::ReadOnly);
        emit depthReady(image, ok ? map : QString(), ok ? QJsonDocument::fromJson(f.readAll()).object().toVariantMap() : QVariantMap());
    };
    if (QFile::exists(map) && QFile::exists(json)) return done();
    auto* p = new QProcess(this);
    connect(p, &QProcess::finished, this, [=] { p->deleteLater(); done(); });
    connect(p, &QProcess::errorOccurred, this, [=](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) { p->deleteLater(); done(); } });
    p->start("nice", {"-n", "10", QDir::homePath() + "/.local/share/macos-rice/depth/bin/python", rice + "/scripts/depth.py", image, map});
}
QString Rip::shotPath(const QString& t) const {
    const QString d = QDir::homePath() + "/Pictures/Screenshots";
    QDir().mkpath(d);
    QString n = t.left(60);
    n.replace(QRegularExpression("[/\\x00-\\x1f]"), "-");
    return d + "/" + uniqueDownload(d, n + " " + QDateTime::currentDateTime().toString("yyyy-MM-dd 'at' HH.mm.ss") + ".png");
}
bool Rip::saveUrl(const QString& p, const QByteArray& b) const { QSaveFile f(p); return f.open(QIODevice::WriteOnly) && f.write(b) == b.size() && f.commit(); }
QString Rip::uniqueDownload(const QString& d, const QString& n) const {
    if (!QFile::exists(d + "/" + n)) return n;
    const int dot = n.endsWith(".tar.gz") || n.endsWith(".tar.xz") ? n.size() - 7 : n.lastIndexOf('.');
    for (int i = 2;; i++) { const QString x = dot > 0 ? n.left(dot) + " " + QString::number(i) + n.mid(dot) : n + " " + QString::number(i); if (!QFile::exists(d + "/" + x)) return x; }
}
