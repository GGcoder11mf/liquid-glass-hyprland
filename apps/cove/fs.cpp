#include "fs.h"
#include "entry.h"
#include "tags.h"
#include <sys/xattr.h>
#include "trash.h"
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDBusArgument>
#include <QDBusInterface>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QImageReader>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QtConcurrent>
#include <dirent.h>
#include <grp.h>
#include <pwd.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <unistd.h>

using Ifaces = QMap<QString, QVariantMap>;
using Objects = QMap<QDBusObjectPath, Ifaces>;
Q_DECLARE_METATYPE(Ifaces)
Q_DECLARE_METATYPE(Objects)
static const char* UD = "org.freedesktop.UDisks2";

Fs::Fs(QObject* p) : QObject(p) {
    qDBusRegisterMetaType<Ifaces>();
    qDBusRegisterMetaType<Objects>();
    m_soon.setSingleShot(true);
    m_soon.setInterval(120);
    connect(&m_soon, &QTimer::timeout, this, &Fs::load);
    auto b = QDBusConnection::systemBus();
    b.connect(UD, "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "InterfacesAdded", this, SLOT(refresh()));
    b.connect(UD, "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "InterfacesRemoved", this, SLOT(refresh()));
    b.connect(UD, "", "org.freedesktop.DBus.Properties", "PropertiesChanged", this, SLOT(refresh()));
    auto* w = new QFileSystemWatcher(this);
    QDir().mkpath(Trash::home() + "/files");
    w->addPath(Trash::home() + "/files");
    const auto check = [this] {
        const bool f = !QDir(Trash::home() + "/files").isEmpty(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
        if (f != m_full) { m_full = f; emit trashChanged(); }
    };
    connect(w, &QFileSystemWatcher::directoryChanged, this, check);
    check();
    load();
}
static QString str(const QVariant& v) { QByteArray b = v.toByteArray(); while (b.endsWith('\0')) b.chop(1); return QFile::decodeName(b); }
static QStringList mounts(const QVariant& v) {
    QStringList r;
    const QDBusArgument a = v.value<QDBusArgument>();
    if (a.currentType() != QDBusArgument::ArrayType) return r;
    a.beginArray();
    while (!a.atEnd()) { QByteArray b; a >> b; while (b.endsWith('\0')) b.chop(1); r << QFile::decodeName(b); }
    a.endArray();
    return r;
}
void Fs::load() {
    auto call = QDBusConnection::systemBus().asyncCall(QDBusMessage::createMethodCall(UD, "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"), 4000);
    auto* w = new QDBusPendingCallWatcher(call, this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* w) {
        w->deleteLater();
        const QDBusPendingReply<Objects> r = *w;
        QVariantList out;
        const auto space = [](const QString& m, QVariantMap& d) { struct statvfs v; if (!m.isEmpty() && statvfs(QFile::encodeName(m).constData(), &v) == 0) { d["free"] = double(v.f_bavail) * v.f_frsize; d["size"] = double(v.f_blocks) * v.f_frsize; } };
        QVariantMap root{{"id", ""}, {"name", "Computer"}, {"mount", "/"}, {"icon", "hard_drive"}, {"eject", false}};
        space("/", root);
        out << root;
        if (r.isValid()) {
            const Objects o = r.value();
            for (auto it = o.begin(); it != o.end(); ++it) {
                const auto& i = it.value();
                if (!i.contains("org.freedesktop.UDisks2.Block")) continue;
                const auto b = i["org.freedesktop.UDisks2.Block"];
                const bool crypt = i.contains("org.freedesktop.UDisks2.Encrypted");
                if (b["HintIgnore"].toBool() || (!i.contains("org.freedesktop.UDisks2.Filesystem") && !crypt)) continue;
                const QStringList m = mounts(i.value("org.freedesktop.UDisks2.Filesystem").value("MountPoints"));
                const auto drive = o.value(b["Drive"].value<QDBusObjectPath>()).value("org.freedesktop.UDisks2.Drive");
                const bool rem = drive["Removable"].toBool() || drive["Ejectable"].toBool() || drive["ConnectionBus"].toString() == "usb" || drive["ConnectionBus"].toString() == "sdio";
                if (m.contains("/") || b["IdUsage"].toString() != (crypt ? "crypto" : "filesystem")) continue;
                bool sys = false;
                for (const auto& p : m) if (p == "/boot" || p.startsWith("/boot/") || p == "/efi" || p == "/home" || p.startsWith("/var") || p.startsWith("/nix") || p == "/root" || p == "/srv" || p == "/tmp") sys = true;
                if (sys) continue;
                if (m.isEmpty() && b["HintSystem"].toBool() && !rem && (b["IdType"] == "vfat" || b["Size"].toULongLong() < 2'000'000'000)) continue;   // EFI and recovery partitions
                QString n = b["IdLabel"].toString();
                if (n.isEmpty()) n = b["HintName"].toString();
                if (n.isEmpty()) { static const char* u[] = {"MB", "GB", "TB"}; double s = b["Size"].toULongLong() / 1e6; int k = 0; while (s >= 1000 && k < 2) { s /= 1000; k++; } n = QString::number(s, 'f', s < 10 && k ? 1 : 0) + " " + u[k] + (rem ? " Drive" : " Volume"); }
                QVariantMap d{{"id", it.key().path()}, {"name", n}, {"mount", m.value(0)}, {"eject", rem || !m.isEmpty()}, {"removable", rem}, {"locked", crypt}, {"size", double(b["Size"].toULongLong())},
                    {"icon", crypt ? "lock" : drive["Optical"].toBool() ? "album" : drive["ConnectionBus"].toString() == "sdio" ? "sd_card" : rem ? "usb" : "hard_drive_2"}};
                space(m.value(0), d);
                out << d;
            }
        }
        for (const auto& v : QStorageInfo::mountedVolumes()) {                    // phones, network shares
            const QByteArray t = v.fileSystemType();
            if (!(t == "cifs" || t.startsWith("nfs") || t == "fuse.sshfs" || t == "fuse.rclone" || t == "fuse.jmtpfs")) continue;
            QVariantMap d{{"id", ""}, {"name", v.rootPath().section('/', -1)}, {"mount", v.rootPath()}, {"icon", "dns"}, {"eject", false}};
            space(v.rootPath(), d);
            out << d;
        }
        if (out != m_devices) { m_devices = out; emit devicesChanged(); }
    });
}
QVariantList Fs::places() const {
    QVariantList l;
    const auto add = [&](const QString& n, const QString& p, const char* i) { if (QFileInfo(p).isDir()) l << QVariantMap{{"name", n}, {"path", QDir::cleanPath(p)}, {"icon", i}}; };
    const auto sp = [](QStandardPaths::StandardLocation s) { return QStandardPaths::writableLocation(s); };
    const QString h = QDir::homePath();
    add("Home", h, "home");
    for (const auto& [s, i] : {std::pair{QStandardPaths::DesktopLocation, "desktop_windows"}, {QStandardPaths::DocumentsLocation, "description"}, {QStandardPaths::DownloadLocation, "download"}, {QStandardPaths::PicturesLocation, "image"}, {QStandardPaths::MusicLocation, "music_note"}, {QStandardPaths::MoviesLocation, "movie"}})
        if (sp(s) != h) add(sp(s).section('/', -1), sp(s), i);
    return l;
}
bool Fs::exists(const QString& p) const { return QFileInfo::exists(p) || QFileInfo(p).isSymLink(); }
bool Fs::isDir(const QString& p) const { return QFileInfo(p).isDir(); }
QString Fs::expand(const QString& t, const QString& cwd) const {
    QString p = t.trimmed();
    if (p.size() > 1 && ((p.startsWith('"') && p.endsWith('"')) || (p.startsWith('\'') && p.endsWith('\'')))) p = p.mid(1, p.size() - 2);
    if (p.startsWith("file://")) return QUrl(p).toLocalFile();
    if (p.startsWith("trash:")) return "trash:";
    if (p == "~" || p.startsWith("~/")) p = QDir::homePath() + p.mid(1);
    else if (!p.startsWith('/')) p = cwd + "/" + p;
    return QDir::cleanPath(p);
}
QStringList Fs::complete(const QString& t, const QString& cwd) const {
    if (t.isEmpty()) return {};
    const QString full = t.endsWith('/') ? expand(t, cwd) + "/" : expand(t, cwd);
    const QString dir = full.section('/', 0, -2), stub = full.section('/', -1);
    QStringList r;
    for (const auto& n : QDir(dir.isEmpty() ? "/" : dir).entryList(QDir::Dirs | QDir::NoDotAndDotDot | (stub.startsWith('.') ? QDir::Hidden : QDir::Dirs), QDir::Name | QDir::IgnoreCase)) if (n.startsWith(stub, Qt::CaseInsensitive)) { r << dir + "/" + n; if (r.size() >= 8) break; }
    return r;
}
QString Fs::iconFor(const QString& p) const { Entry e; return statEntry(p, e) ? e.k.icon : "folder"; }
QVariantMap Fs::stat(const QString& p) const {
    Entry e;
    if (!statEntry(p, e)) return {};
    struct ::stat s{};
    ::lstat(QFile::encodeName(p).constData(), &s);
    const passwd* u = getpwuid(s.st_uid);
    const group*  g = getgrgid(s.st_gid);
    return {{"name", e.name}, {"path", p}, {"isDir", e.dir}, {"size", double(e.size)}, {"disk", double(s.st_blocks) * 512}, {"mtime", QDateTime::fromSecsSinceEpoch(e.mtime)}, {"btime", QDateTime::fromSecsSinceEpoch(e.btime)}, {"atime", QDateTime::fromSecsSinceEpoch(e.atime)},
        {"mode", int(e.mode & 07777)}, {"owner", u ? QString::fromLocal8Bit(u->pw_name) : QString::number(s.st_uid)}, {"group", g ? QString::fromLocal8Bit(g->gr_name) : QString::number(s.st_gid)}, {"mine", s.st_uid == getuid()}, {"kind", e.k.kind}, {"comment", e.k.comment}, {"mime", e.k.mime},
        {"icon", e.k.icon}, {"isLink", e.link}, {"target", e.link ? QFile::symLinkTarget(p) : QString()}, {"tags", e.tags}, {"look", e.look}, {"thumb", !e.dir ? "image://thumb/" + QString::number(e.mtime) + "/" + QString::fromLatin1(QUrl::toPercentEncoding(p)) : QString()}};
}

// ── opening ──
static QString desktopFile(const QString& id) { return QStandardPaths::locate(QStandardPaths::ApplicationsLocation, id); }
static QVariantMap appInfo(const QString& id) {
    const QString f = desktopFile(id);
    if (f.isEmpty()) return {};
    QFile file(f);
    if (!file.open(QIODevice::ReadOnly)) return {};
    QVariantMap m{{"id", id}};
    bool in = false;
    for (const auto& l0 : file.readAll().split('\n')) {
        const auto l = l0.trimmed();
        if (l.startsWith('[')) in = l == "[Desktop Entry]";
        if (!in) continue;
        if (l.startsWith("Name=") && !m.contains("name")) m["name"] = QString::fromUtf8(l.mid(5));
        else if (l.startsWith("Icon=")) m["icon"] = QString::fromUtf8(l.mid(5));
        else if (l == "NoDisplay=true" || l == "Hidden=true") m["hidden"] = true;
        else if (l == "Terminal=true") m["terminal"] = true;
    }
    return m;
}
void Fs::open(const QStringList& paths) {
    for (const auto& p : paths) {
        if (p.endsWith(".desktop")) { QProcess::startDetached("gio", {"launch", p}); continue; }
        remember(p);
        QProcess::startDetached("gio", {"open", p}, QFileInfo(p).path());
    }
}
void Fs::openWith(const QString& id, const QStringList& paths) {
    for (const auto& p : paths) remember(p);
    QProcess::startDetached("gio", QStringList{"launch", desktopFile(id)} + paths);
}
template <class F> static void later(QObject* o, const QJSValue& cb, F&& f) {
    QtConcurrent::run(std::forward<F>(f)).then(o, [cb, o](const QVariantList& v) {
        QJSEngine* e = qjsEngine(o);
        if (!e || !cb.isCallable()) return;
        QJSValueList a;
        for (const auto& x : v) a << e->toScriptValue(x);
        cb.call(a);
    });
}
static QByteArray out(const QString& prog, const QStringList& a, int ms = 5000) {
    QProcess p;
    auto env = QProcessEnvironment::systemEnvironment();
    env.insert("LC_ALL", "C.UTF-8");
    p.setProcessEnvironment(env);
    p.setStandardInputFile(QProcess::nullDevice());
    p.start(prog, a);
    if (!p.waitForFinished(ms)) { p.kill(); p.waitForFinished(300); return {}; }
    return p.readAllStandardOutput();
}
void Fs::appsFor(const QString& mime, const QJSValue& cb) {
    later(this, cb, [mime]() -> QVariantList {
        QVariantList r;
        QStringList  seen;
        const auto lines = QString::fromUtf8(out("gio", {"mime", mime})).split('\n');
        const QString def = lines.value(0).section(": ", 1).trimmed();
        const auto add = [&](const QString& id) {
            if (id.isEmpty() || seen.contains(id)) return;
            seen << id;
            auto m = appInfo(id);
            if (m.isEmpty()) return;
            m["isDefault"] = id == def;
            r << m;
        };
        if (def.endsWith(".desktop")) add(def);
        for (const auto& l : lines) if (l.startsWith('\t')) add(l.trimmed());
        return {QVariant(r)};
    });
}
void Fs::allApps(const QJSValue& cb) {
    later(this, cb, []() -> QVariantList {
        QMap<QString, QVariant> r;
        for (const auto& d : QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation))
            for (const auto& f : QDir(d).entryList({"*.desktop"}, QDir::Files)) { const auto m = appInfo(f); if (!m.isEmpty() && !m.contains("hidden") && !m.contains("terminal")) r[m["name"].toString().toLower() + f] = m; }
        return {QVariant(r.values())};
    });
}
void Fs::setDefaultApp(const QString& mime, const QString& id) { QProcess::startDetached("gio", {"mime", mime, id}); }
void Fs::terminal(const QString& dir) {
    for (const char* t : {"foot", "kitty", "alacritty", "konsole", "xterm"}) if (!QStandardPaths::findExecutable(t).isEmpty()) { QProcess::startDetached(t, {}, dir); return; }
}
// ── drives ──
void Fs::mount(const QString& dev, const QJSValue& cb) {
    auto m = QDBusMessage::createMethodCall(UD, dev, "org.freedesktop.UDisks2.Filesystem", "Mount");
    m << QVariantMap();
    m.setInteractiveAuthorizationAllowed(true);
    auto* w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(m, 60000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [cb](QDBusPendingCallWatcher* w) { w->deleteLater(); const QDBusPendingReply<QString> r = *w; if (cb.isCallable()) cb.call({r.isError() ? QString() : r.value(), r.isError() ? r.error().message() : QString()}); });
}
void Fs::eject(const QString& dev, const QJSValue& cb) {
    auto bus = QDBusConnection::systemBus();
    auto m = QDBusMessage::createMethodCall(UD, dev, "org.freedesktop.UDisks2.Filesystem", "Unmount");
    m << QVariantMap();
    m.setInteractiveAuthorizationAllowed(true);
    auto* w = new QDBusPendingCallWatcher(bus.asyncCall(m, 120000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, cb, dev, bus](QDBusPendingCallWatcher* w) {
        w->deleteLater();
        const QDBusPendingReply<> r = *w;
        if (r.isError() && !r.error().name().endsWith("NotMounted")) { if (cb.isCallable()) cb.call({r.error().message()}); return; }
        QDBusInterface  b(UD, dev, "org.freedesktop.UDisks2.Block", bus);
        const QString   drive = b.property("Drive").value<QDBusObjectPath>().path();
        QDBusInterface  d(UD, drive, "org.freedesktop.UDisks2.Drive", bus);
        if (d.property("CanPowerOff").toBool() && d.property("Removable").toBool()) d.asyncCall("PowerOff", QVariantMap());
        else if (d.property("Ejectable").toBool()) d.asyncCall("Eject", QVariantMap());
        if (cb.isCallable()) cb.call({QString()});
    });
}
void Fs::setTags(const QStringList& paths, const QString& tag, bool on) {
    for (const auto& p : paths) { QStringList t = readTags(QFile::encodeName(p)); t.removeAll(tag); if (on) t << tag; TagIndex::get()->set(p, t); }
}
bool Fs::setLook(const QStringList& paths, const QString& look) {
    bool ok = true;
    for (const auto& p : paths) {
        const QByteArray f = QFile::encodeName(p), v = look.toUtf8();
        if (look.isEmpty() || look == "|") removexattr(f.constData(), "user.rice.folder");
        else if (setxattr(f.constData(), "user.rice.folder", v.constData(), v.size(), 0) != 0) ok = false;
        emit TagIndex::get()->changed(p);
    }
    return ok;
}
void Fs::clearTags(const QStringList& paths) { for (const auto& p : paths) TagIndex::get()->set(p, {}); }

// ── slow answers ──
static void du(const QByteArray& p, double& b, double& f, double& d) {
    struct ::stat s;
    if (::lstat(p.constData(), &s) != 0) return;
    if (!S_ISDIR(s.st_mode)) { b += s.st_size; f++; return; }
    d++;
    DIR* dir = opendir(p.constData());
    if (!dir) return;
    while (dirent* e = readdir(dir)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) du(p + "/" + e->d_name, b, f, d);
    closedir(dir);
}
void Fs::folderSize(const QStringList& ps, const QJSValue& cb) {
    later(this, cb, [ps]() -> QVariantList { double b = 0, f = 0, d = 0; for (const auto& p : ps) du(QFile::encodeName(p), b, f, d); return {b, f, d}; });
}
void Fs::checksum(const QString& p, const QString& a, const QJSValue& cb) {
    later(this, cb, [p, a]() -> QVariantList {
        QCryptographicHash h(a == "md5" ? QCryptographicHash::Md5 : a == "sha1" ? QCryptographicHash::Sha1 : a == "sha512" ? QCryptographicHash::Sha512 : QCryptographicHash::Sha256);
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly) || !h.addData(&f)) return {QString()};
        return {QString::fromLatin1(h.result().toHex())};
    });
}
void Fs::media(const QString& p, const QString& kind, const QJSValue& cb) {
    later(this, cb, [p, kind]() -> QVariantList {
        QVariantList r;
        const auto add = [&](const char* k, const QString& v) { if (!v.isEmpty()) r << QVariantMap{{"k", k}, {"v", v}}; };
        if (kind == "image") { QImageReader i(p); const QSize s = i.size(); if (s.isValid()) { add("Dimensions", QString("%1 × %2").arg(s.width()).arg(s.height())); add("Resolution", QString::number(s.width() * double(s.height()) / 1e6, 'f', 1) + " megapixels"); } }
        if (kind == "pdf") for (const auto& l : out("pdfinfo", {p}).split('\n')) for (const char* k : {"Title", "Author", "Pages", "Page size"}) if (l.startsWith(QByteArray(k) + ":")) add(k, QString::fromUtf8(l.mid(strlen(k) + 1)).trimmed());
        if (kind == "video" || kind == "audio" || kind == "image") {
            const auto o = QJsonDocument::fromJson(out("ffprobe", {"-v", "error", "-of", "json", "-show_format", "-show_streams", p})).object();
            const auto f = o["format"].toObject();
            const auto t = f["tags"].toObject();
            if (kind != "image") {
                const int s = int(f["duration"].toString().toDouble());
                if (s) add("Duration", s >= 3600 ? QString::asprintf("%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : QString::asprintf("%d:%02d", s / 60, s % 60));
                for (const auto& v : o["streams"].toArray()) {
                    const auto st = v.toObject();
                    if (st["codec_type"] == "video" && kind == "video") { add("Dimensions", QString("%1 × %2").arg(st["width"].toInt()).arg(st["height"].toInt())); const auto fr = st["avg_frame_rate"].toString().split('/'); if (fr.size() == 2 && fr[1].toDouble() > 0) add("Frame rate", QString::number(fr[0].toDouble() / fr[1].toDouble(), 'f', 2).remove(QRegularExpression("\\.?0+$")) + " fps"); add("Video", st["codec_name"].toString().toUpper()); }
                    if (st["codec_type"] == "audio") add("Audio", st["codec_name"].toString().toUpper() + ", " + QString::number(st["sample_rate"].toString().toInt() / 1000.0) + " kHz");
                }
                if (const int br = f["bit_rate"].toString().toInt()) add("Bit rate", QString::number(br / 1000) + " kbit/s");
                for (const auto& [k, n] : {std::pair{"title", "Title"}, {"artist", "Artist"}, {"album", "Album"}}) add(n, t.contains(k) ? t[k].toString() : t[QString(k).toUpper()].toString());
            }
        }
        return {QVariant(r)};
    });
}
void Fs::head(const QString& p, int n, const QJSValue& cb) {
    later(this, cb, [p, n]() -> QVariantList {
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) return {QString(), false};
        const QByteArray b = f.read(n);
        if (b.left(4096).contains('\0')) return {QString(), true};
        return {QString::fromUtf8(b), false};
    });
}
void Fs::listArchive(const QString& p, const QJSValue& cb) {
    later(this, cb, [p]() -> QVariantList { auto l = QString::fromUtf8(out("bsdtar", {"-t", "-f", p}, 6000)).split('\n', Qt::SkipEmptyParts); const int n = l.size(); return {l.mid(0, 400), n}; });
}
QString Fs::chmod(const QStringList& ps, int mode, bool deep) {
    QString err;
    const std::function<void(const QString&)> go = [&](const QString& p) {
        const QFileInfo i(p);
        if (i.isSymLink()) return;
        int m = mode;
        if (deep && !i.isDir()) m &= (i.permissions() & QFile::ExeUser) ? 07777 : ~0111;       // files keep not being executable
        if (::chmod(QFile::encodeName(p).constData(), m) != 0) err = QString::fromLocal8Bit(strerror(errno));
        if (deep && i.isDir()) for (const auto& n : QDir(p).entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot)) go(p + "/" + n);
    };
    for (const auto& p : ps) go(p);
    return err;
}
QStringList Fs::templates() const {
    const QString d = QStandardPaths::writableLocation(QStandardPaths::TemplatesLocation);
    QStringList r;
    if (!d.isEmpty() && d != QDir::homePath()) for (const auto& i : QDir(d).entryInfoList(QDir::Files, QDir::Name)) r << i.filePath();
    return r;
}
bool Fs::isDefaultManager() const { return out("gio", {"mime", "inode/directory"}).split('\n').value(0).trimmed().endsWith("rice.cove.desktop"); }
void Fs::makeDefaultManager(bool on) {
    for (const char* m : {"inode/directory", "x-scheme-handler/trash"}) QProcess::startDetached("gio", {"mime", m, on ? "rice.cove.desktop" : "org.kde.dolphin.desktop"});
}
// recently-used.xbel is shared with GTK apps: only ever add or refresh one bookmark, never rewrite the rest
void Fs::remember(const QString& p) {
    if (QFileInfo(p).isDir() || qEnvironmentVariableIsSet("MACOS_TEST")) return;
    const QString f = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/recently-used.xbel";
    QFile in(f);
    QByteArray x;
    if (in.open(QIODevice::ReadOnly)) x = in.readAll();
    if (x.isEmpty()) x = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<xbel version=\"1.0\"\n      xmlns:bookmark=\"http://www.freedesktop.org/standards/desktop-bookmarks\"\n      xmlns:mime=\"http://www.freedesktop.org/standards/shared-mime-info\"\n>\n</xbel>\n";
    const int end = x.lastIndexOf("</xbel>");
    if (end < 0) return;
    const QByteArray href = "href=\"" + QString::fromLatin1(QUrl::fromLocalFile(p).toEncoded()).toHtmlEscaped().toUtf8() + "\"", now = QDateTime::currentDateTimeUtc().toString("yyyy-MM-ddTHH:mm:ss.zzz000Z").toLatin1();
    if (const int i = x.indexOf(href); i > 0) {
        const int close = x.indexOf('>', i), v = x.indexOf("visited=\"", i);
        if (v < 0 || v > close) return;
        const int q = x.indexOf('"', v + 9);
        x.replace(v + 9, q - v - 9, now);
    } else {
        Entry e;
        if (!statEntry(p, e)) return;
        x.insert(end, "  <bookmark " + href + " added=\"" + now + "\" modified=\"" + now + "\" visited=\"" + now + "\">\n    <info>\n      <metadata owner=\"http://freedesktop.org\">\n        <mime:mime-type type=\"" + e.k.mime.toUtf8() + "\"/>\n        <bookmark:applications>\n          <bookmark:application name=\"Cove\" exec=\"&apos;rice-cove %u&apos;\" modified=\"" + now + "\" count=\"1\"/>\n        </bookmark:applications>\n      </metadata>\n    </info>\n  </bookmark>\n");
    }
    QSaveFile o(f);
    if (o.open(QIODevice::WriteOnly)) { o.setPermissions(QFile::ReadOwner | QFile::WriteOwner); o.write(x); o.commit(); }
}
