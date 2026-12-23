#include "thumbs.h"
#include "entry.h"
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QIcon>
#include <QImageReader>
#include <QPainter>
#include <QPixmap>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>

static QByteArray grab(const QString& prog, const QStringList& a, int ms = 8000) {
    QProcess p;
    p.setStandardInputFile(QProcess::nullDevice());
    p.setStandardErrorFile(QProcess::nullDevice());
    p.start(prog, a);
    if (!p.waitForFinished(ms)) { p.kill(); p.waitForFinished(500); return {}; }
    return p.readAllStandardOutput();
}
static QImage make(const QString& path, const QString& kind, int n) {
    if (kind == "image") {
        QImageReader r(path);
        r.setAutoTransform(true);
        r.setAllocationLimit(1024);
        const QSize s = r.size();
        if (s.isValid() && (s.width() > n || s.height() > n || path.endsWith(".svg", Qt::CaseInsensitive))) r.setScaledSize(s.scaled(n, n, Qt::KeepAspectRatio));
        QImage im = r.read();
        if (im.isNull()) im = QImage::fromData(grab("ffmpeg", {"-v", "error", "-i", path, "-frames:v", "1", "-vf", QString("scale='min(%1,iw)':-2").arg(n), "-f", "image2pipe", "-c:v", "png", "-"}));   // avif, heic, raw…
        return im;
    }
    if (kind == "video") {
        const double d = QString::fromLatin1(grab("ffprobe", {"-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path}, 4000)).toDouble();
        return QImage::fromData(grab("ffmpeg", {"-v", "error", "-ss", QString::number(qMin(d * 0.15, 60.0), 'f', 2), "-i", path, "-an", "-frames:v", "1", "-vf", QString("scale=%1:%1:force_original_aspect_ratio=decrease").arg(n), "-f", "image2pipe", "-c:v", "png", "-"}));
    }
    if (kind == "audio") return QImage::fromData(grab("ffmpeg", {"-v", "error", "-i", path, "-an", "-frames:v", "1", "-vf", QString("scale=%1:-2").arg(n), "-f", "image2pipe", "-c:v", "png", "-"}, 4000));
    if (kind == "pdf") return QImage::fromData(grab("pdftoppm", {"-png", "-singlefile", "-f", "1", "-scale-to", QString::number(n), path}));
    return {};
}
static QImage thumb(const QString& path, qint64 mtime, int want) {
    static const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/thumbnails";
    const bool big = want > 256;
    const QByteArray uri = QUrl::fromLocalFile(path).toEncoded(), md5 = QCryptographicHash::hash(uri, QCryptographicHash::Md5).toHex();
    const QString dir = cache + (big ? "/x-large/" : "/large/"), file = dir + md5 + ".png";
    const bool store = !path.startsWith(cache);
    if (store) {
        for (const QString& f : {file, cache + "/x-large/" + md5 + ".png"}) {
            QImageReader r(f);
            if (!r.canRead() || r.text("Thumb::MTime").toLongLong() != mtime) continue;
            const QSize s = r.size();
            if (s.isValid() && qMax(s.width(), s.height()) > want) r.setScaledSize(s.scaled(want, want, Qt::KeepAspectRatio));
            const QImage im = r.read();
            if (!im.isNull()) return im;
        }
        if (QFile::exists(cache + "/fail/cove/" + md5 + "-" + QString::number(mtime))) return {};
    }
    Entry e;
    if (!statEntry(path, e)) return {};
    const int n = big ? 512 : 256;
    QImage im = make(path, e.k.kind, n);
    if (im.isNull()) {
        if (store) { QDir().mkpath(cache + "/fail/cove"); QFile f(cache + "/fail/cove/" + md5 + "-" + QString::number(mtime)); (void)f.open(QIODevice::WriteOnly); }
        return {};
    }
    if (im.width() > n || im.height() > n) im = im.scaled(n, n, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (store) {
        QImage out = im;
        out.setText("Thumb::URI", QString::fromLatin1(uri));
        out.setText("Thumb::MTime", QString::number(mtime));
        out.setText("Software", "Cove");
        QDir().mkpath(dir);
        QSaveFile f(file);
        if (f.open(QIODevice::WriteOnly)) { f.setPermissions(QFile::ReadOwner | QFile::WriteOwner); out.save(&f, "PNG", 80); f.commit(); }
    }
    return im;
}
class Resp : public QQuickImageResponse {
  public:
    QImage            im;
    std::atomic<bool> off{false};
    QQuickTextureFactory* textureFactory() const override { return QQuickTextureFactory::textureFactoryForImage(im); }
    QString errorString() const override { return im.isNull() ? QStringLiteral("no preview") : QString(); }
    void cancel() override { off = true; }
};
ThumbProvider::ThumbProvider() { pool.setMaxThreadCount(qBound(2, QThread::idealThreadCount() / 3, 4)); }
QQuickImageResponse* ThumbProvider::requestImageResponse(const QString& id, const QSize& size) {
    auto* r = new Resp;
    const qint64  t = id.section('/', 0, 0).toLongLong();
    const QString p = QUrl::fromPercentEncoding(id.section('/', 1).toLatin1());
    const int     want = size.width() > 0 ? size.width() : 256;
    pool.start([r, p, t, want] {
        if (!r->off) r->im = thumb(p, t, want);
        emit r->finished();
    }, ++order);                                                     // newest first: what is on screen now
    return r;
}
QPixmap IconProvider::requestPixmap(const QString& id, QSize* size, const QSize& want) {
    const int n = want.width() > 0 ? want.width() : 128;
    const QString name = QUrl::fromPercentEncoding(id.toLatin1());
    QIcon ic = name.startsWith('/') ? QIcon(name) : QIcon::fromTheme(name);
    if (ic.isNull() && name.contains('-')) {                         // text-x-foo → text-x-generic, application-x-foo → …
        const QString g = name.section('-', 0, 0);
        ic = QIcon::fromTheme(g + "-x-generic");
    }
    if (ic.isNull()) ic = QIcon::fromTheme("text-x-generic");
    QPixmap p = ic.pixmap(QSize(n, n), 1.0);
    if (size) *size = p.size();
    return p;
}
