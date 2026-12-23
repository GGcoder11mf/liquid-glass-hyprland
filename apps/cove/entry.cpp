#include "entry.h"
#include <QDir>
#include <QFile>
#include <QSet>
#include <QStandardPaths>
#include <fcntl.h>
#include <sys/xattr.h>
#include <unistd.h>

QString ext(const QString& n) {
    const int i = n.lastIndexOf('.');
    if (i <= 0) return {};
    const QString e = n.mid(i).toLower();
    static const QStringList dbl{".tar.gz", ".tar.xz", ".tar.zst", ".tar.bz2"};
    for (const auto& d : dbl) if (n.endsWith(d, Qt::CaseInsensitive)) return d;
    return e;
}
QStringList readTags(const QByteArray& p) {
    char b[1024];
    const ssize_t n = lgetxattr(p.constData(), "user.xdg.tags", b, sizeof b);
    return n > 0 ? QString::fromUtf8(b, n).split(',', Qt::SkipEmptyParts) : QStringList();
}
QString readLook(const QByteArray& p) {
    char b[128];
    const ssize_t n = getxattr(p.constData(), "user.rice.folder", b, sizeof b);
    return n > 0 ? QString::fromUtf8(b, n) : QString();
}
static QString classify(const QMimeType& t) {
    const QString n = t.name();
    if (n.startsWith("image/")) return "image";
    if (n.startsWith("video/")) return "video";
    if (n.startsWith("audio/")) return "audio";
    if (n == "application/pdf") return "pdf";
    if (n.startsWith("font/") || n.contains("font")) return "font";
    if (n == "application/x-desktop") return "app";
    static const QStringList arc{"zip", "tar", "compress", "7z", "rar", "gzip", "xz", "zstd", "bzip", "iso9660", "x-cpio", "debian", "rpm", "java-archive"};
    for (const auto& a : arc) if (n.contains(a) && !n.contains("openxml") && !n.contains("opendocument")) return "archive";
    if (n.contains("officedocument") || n.contains("opendocument") || n.contains("msword") || n.contains("ms-excel") || n.contains("ms-powerpoint") || n == "application/rtf" || n.contains("epub")) return "doc";
    if (t.inherits("text/plain")) {
        static const QStringList plain{"text/plain", "text/markdown", "text/csv", "text/x-log", "text/x-readme"};
        return plain.contains(n) ? "text" : "code";
    }
    if (n.contains("json") || n.contains("xml") || n.contains("javascript") || n.contains("shellscript")) return "code";
    return "other";
}
Kind kindOf(const QString& path, const QString& name, bool dir, uint mode, bool sniff) {
    static QMutex                m;
    static QMimeDatabase         db;
    static QHash<QString, Kind>  cache;
    static const QHash<QString, QString> special = [] {
        QHash<QString, QString> h;
        const auto a = [&](QStandardPaths::StandardLocation l, const char* i) { h[QStandardPaths::writableLocation(l)] = i; };
        h[QDir::homePath()] = "user-home";
        h["/"] = "drive-harddisk";
        a(QStandardPaths::DesktopLocation, "user-desktop");
        a(QStandardPaths::DocumentsLocation, "folder-documents");
        a(QStandardPaths::DownloadLocation, "folder-download");
        a(QStandardPaths::MusicLocation, "folder-music");
        a(QStandardPaths::PicturesLocation, "folder-pictures");
        a(QStandardPaths::MoviesLocation, "folder-videos");
        a(QStandardPaths::TemplatesLocation, "folder-templates");
        a(QStandardPaths::PublicShareLocation, "folder-publicshare");
        return h;
    }();
    QMutexLocker l(&m);
    if (dir) {
        const QString ic = special.value(path, "folder");
        const QString key = "/" + ic;
        auto it = cache.find(key);
        if (it == cache.end()) it = cache.insert(key, {"inode/directory", "Folder", ic, "folder"});
        return *it;
    }
    const QString e = ext(name);
    QString key = e;
    QMimeType t;
    if (e.isEmpty() || !(cache.contains(e))) {
        if (e.isEmpty() || db.mimeTypeForFile(name, QMimeDatabase::MatchExtension).isDefault()) {
            if (!sniff) key = "?" + QString::number((mode & 0111) != 0);
            else { l.unlock(); t = db.mimeTypeForFile(path, QMimeDatabase::MatchDefault); l.relock(); key = ":" + t.name(); }
        } else t = db.mimeTypeForFile(name, QMimeDatabase::MatchExtension);
    }
    auto it = cache.find(key);
    if (it == cache.end()) {
        Kind k;
        if (!t.isValid()) k = {"application/octet-stream", (mode & 0111) ? "Executable" : "Document", (mode & 0111) ? "application-x-executable" : "text-x-generic", "other"};
        else {
            k = {t.name(), t.comment(), t.iconName(), classify(t)};
            if (!k.comment.isEmpty()) k.comment[0] = k.comment[0].toUpper();
        }
        it = cache.insert(key, k);
    }
    return *it;
}
bool statEntry(const QString& path, Entry& e, bool sniff) {
    const QByteArray p = QFile::encodeName(path);
    struct statx s;
    if (statx(AT_FDCWD, p.constData(), AT_SYMLINK_NOFOLLOW | AT_STATX_DONT_SYNC, STATX_BASIC_STATS | STATX_BTIME, &s) != 0) return false;
    e.path = path;
    if (e.name.isEmpty()) e.name = path == "/" ? "/" : path.section('/', -1);
    e.hidden = e.name.startsWith('.');
    e.link = S_ISLNK(s.stx_mode);
    e.btime = s.stx_btime.tv_sec;
    if (e.link) {
        struct statx t;
        if (statx(AT_FDCWD, p.constData(), AT_STATX_DONT_SYNC, STATX_BASIC_STATS, &t) == 0) s = t;
        else e.broken = true;
    }
    e.mode = s.stx_mode;
    e.dir = S_ISDIR(s.stx_mode);
    e.size = e.dir ? 0 : qint64(s.stx_size);
    e.mtime = s.stx_mtime.tv_sec;
    e.atime = s.stx_atime.tv_sec;
    e.k = kindOf(path, e.name, e.dir, e.mode, sniff && S_ISREG(s.stx_mode));
    e.tags = readTags(p);
    if (e.dir) e.look = readLook(p);
    return true;
}
bool ofKind(const Kind& k, const QString& what) {
    static const QStringList known{"folder", "image", "video", "audio", "pdf", "text", "code", "archive", "font", "app", "doc", "other"};
    return known.contains(what) ? k.kind == what : k.comment.contains(what, Qt::CaseInsensitive);
}
QStringList suffixesOf(const QString& kind) {
    static const QVector<QPair<QString, Kind>> all = [] {
        QSet<QString> seen;
        QVector<QPair<QString, Kind>> v;
        for (const auto& t : QMimeDatabase().allMimeTypes())
            for (const auto& x : t.suffixes()) if (const QString l = x.toLower(); !seen.contains(l)) { seen << l; v << qMakePair(l, kindOf({}, "x." + l, false, 0, false)); }
        return v;
    }();
    QStringList r;
    for (const auto& [x, k] : all) if (ofKind(k, kind)) r << x;
    return r;
}
