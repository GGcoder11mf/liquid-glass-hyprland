#include <QCoreApplication>
#include "suite.h"
#include "os.h"
#include <QClipboard>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QCollator>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPainter>
#include <QPainterPath>
#include <QSaveFile>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QXmlStreamReader>
#include <sys/xattr.h>
#include <unistd.h>

QString stateDir() {
    const QString d = qEnvironmentVariable("MACOS_STATE", QDir::homePath() + "/.local/state/macos");
    QDir().mkpath(d);
    return d;
}
bool writeAtomic(const QString& path0, const QByteArray& data, QString* err) {
    // write next to the real file, then swap: a crash or a full disk never leaves half a document
    const QFileInfo fi(path0);
    QString path = path0;
    if (fi.isSymLink()) path = fi.exists() ? fi.canonicalFilePath() : fi.symLinkTarget();
    QSaveFile f(path);
    f.setDirectWriteFallback(!QFileInfo(QFileInfo(path).path()).isWritable());       // folder is read-only but the file is not
    if (!f.open(QIODevice::WriteOnly)) { if (err) *err = f.errorString(); return false; }
    if (QFile::exists(path) && f.handle() >= 0) {
        const QByteArray p = QFile::encodeName(path);
        char names[4096];
        const ssize_t n = listxattr(p.constData(), names, sizeof names);
        for (ssize_t i = 0; i < n; i += qstrlen(names + i) + 1) {                    // tags and the like
            char v[8192];
            const ssize_t l = getxattr(p.constData(), names + i, v, sizeof v);
            if (l >= 0) fsetxattr(f.handle(), names + i, v, l, 0);
        }
    }
    if (f.write(data) != data.size() || !f.flush()) { if (err) *err = f.errorString(); f.cancelWriting(); return false; }
    if (f.handle() >= 0) ::fdatasync(f.handle());
    if (!f.commit()) { if (err) *err = f.errorString(); return false; }
    return true;
}
QString uniquePath(const QString& dir, const QString& base, const QString& ext) {
    QString p = dir + "/" + base + ext;
    for (int i = 2; QFileInfo::exists(p) || QFileInfo(p).isSymLink(); i++) p = dir + "/" + base + " " + QString::number(i) + ext;
    return p;
}

void Sys::raise(const QString& id) { Os::hypr(QString("/dispatch hl.dsp.focus({ window = \"class:^(%1)$\" })").arg(QString(id).replace(".", "\\\\.")).toUtf8()); Os::hypr("/dispatch hl.dsp.window.bring_to_top()"); }
void Sys::hypr(const QString& l) { Os::hypr("/dispatch " + l.toUtf8()); }
QVariantList Sys::places() const {
    QVariantList r;
    const auto a = [&](const QString& n, const QString& p, const QString& i) { if (QDir(p).exists()) r << QVariantMap{{"name", n}, {"path", p}, {"icon", i}}; };
    using S = QStandardPaths;
    a("Home", QDir::homePath(), "home");
    a("Desktop", S::writableLocation(S::DesktopLocation), "desktop_windows");
    a("Documents", S::writableLocation(S::DocumentsLocation), "description");
    a("Downloads", S::writableLocation(S::DownloadLocation), "download");
    a("Pictures", S::writableLocation(S::PicturesLocation), "image");
    a("Music", S::writableLocation(S::MusicLocation), "music_note");
    a("Movies", S::writableLocation(S::MoviesLocation), "movie");
    for (const auto& v : QStorageInfo::mountedVolumes()) {
        const QString p = v.rootPath();
        if (p.startsWith("/run/media/") || p.startsWith("/mnt/") || p.startsWith("/media/")) a(v.displayName().section('/', -1), p, "hard_drive");
    }
    a("Computer", "/", "computer");
    return r;
}
QVariantMap Sys::list(const QString& dir, const QStringList& globs, bool hidden) const {
    QVariantList out;
    QDir d(dir);
    if (!d.isReadable()) return {{"error", "You don’t have permission to open this folder"}, {"items", out}};
    auto f = QDir::AllDirs | QDir::Files | QDir::NoDotAndDotDot;
    if (hidden) f |= QDir::Hidden;
    auto l = d.entryInfoList({}, f);
    QCollator c;
    c.setNumericMode(true);
    c.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(l.begin(), l.end(), [&](const QFileInfo& a, const QFileInfo& b) { return a.isDir() != b.isDir() ? a.isDir() : c.compare(a.fileName(), b.fileName()) < 0; });
    for (const auto& i : l) out << QVariantMap{{"name", i.fileName()}, {"path", i.filePath()}, {"dir", i.isDir()}, {"size", double(i.size())}, {"time", i.lastModified()}, {"ok", i.isDir() || globs.isEmpty() || QDir::match(globs, i.fileName())}};
    return {{"items", out}, {"error", ""}};
}
QString Sys::dirName(const QString& p) const { return QFileInfo(p).path(); }
QString Sys::baseName(const QString& p) const { return QFileInfo(p).fileName(); }
QString Sys::folder(const QString& w) const {
    using S = QStandardPaths;
    static const QHash<QString, S::StandardLocation> m{{"documents", S::DocumentsLocation}, {"pictures", S::PicturesLocation}, {"music", S::MusicLocation}, {"movies", S::MoviesLocation}, {"downloads", S::DownloadLocation}};
    return m.contains(w) ? S::writableLocation(m[w]) : QDir::homePath();
}
bool    Sys::exists(const QString& p) const { return QFileInfo::exists(p); }
bool    Sys::mkdir(const QString& p) { return QDir().mkpath(p); }
QString Sys::local(const QString& s) const { return s.startsWith("file:") ? QUrl(s).toLocalFile() : s; }
void    Sys::answer(const QString& j) { if (!j.isEmpty()) { fputs(j.toUtf8().constData(), stdout); fflush(stdout); } QCoreApplication::exit(j.isEmpty() ? 1 : 0); }
QUrl    Sys::url(const QString& p) const { return QUrl::fromLocalFile(p); }
bool    Sys::trash(const QString& p) { return QFile::moveToTrash(p); }
void    Sys::copyFiles(const QStringList& l) {
    auto* m = new QMimeData;
    QList<QUrl> u;
    for (const auto& p : l) u << QUrl::fromLocalFile(p);
    m->setUrls(u);
    QGuiApplication::clipboard()->setMimeData(m);
}
void Sys::reveal(const QString& p) {
    auto m = QDBusMessage::createMethodCall("org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1", "ShowItems");
    m << QStringList{QUrl::fromLocalFile(p).toString()} << QString();
    QDBusConnection::sessionBus().send(m);
}
// long double does not fit through QML, so the last answer travels as text with full precision
QVariantMap Sys::calc(const QString& e, bool deg, double hi, const QString& ans, const QVariantMap& vars) const {
    Calc::Options o;
    o.degrees = deg;
    o.ans = ans.isEmpty() ? hi : strtold(ans.toLatin1().constData(), nullptr);
    for (auto it = vars.begin(); it != vars.end(); ++it) o.vars[it.key()] = strtold(it.value().toString().toLatin1().constData(), nullptr);
    const auto r = Calc::eval(e, o);
    char b[64];
    snprintf(b, sizeof b, "%.21Lg", r.v);
    return {{"ok", r.ok()}, {"error", r.error}, {"text", r.ok() ? Calc::format(r.v) : QString()}, {"raw", QString::fromLatin1(b)}, {"value", double(r.v)}};
}
QVariantMap Sys::plot(const QString& e, double x0, double x1, int n, bool deg) const {
    Calc::Options o;
    o.degrees = deg;
    QVariantList y;
    QString err;
    int good = 0;
    for (int i = 0; i < n; i++) {
        o.vars["x"] = x0 + (x1 - x0) * i / qMax(1, n - 1);
        const auto r = Calc::eval(e, o);
        if (r.ok()) good++; else err = r.error;
        y << (r.ok() ? double(r.v) : qQNaN());
    }
    return {{"ok", good > 0}, {"error", good ? QString() : err}, {"y", y}};
}
QVariantMap Sys::icalc(const QString& e, int base, int bits, bool sg, const QString& ans) const {
    const auto r = Calc::ieval(e, base, bits, sg, ans.toULongLong(nullptr, 16));
    QVariantMap m{{"ok", r.ok()}, {"error", r.error}, {"hex", QString::number(r.v, 16)}};
    for (int b : {2, 8, 10, 16}) m["b" + QString::number(b)] = Calc::iformat(r.v, b, bits, sg);
    m["bits"] = QString::number(r.v, 2).rightJustified(bits, '0');
    m["ascii"] = r.v >= 32 && r.v < 0x110000 && !(r.v >= 0xD800 && r.v < 0xE000) ? QString::fromUcs4(reinterpret_cast<const char32_t*>(&r.v), 1) : QString();
    return m;
}
void Sys::rates() {
    const QString cache = stateDir() + "/ecb-rates.xml";
    const auto parse = [this](const QByteArray& d, bool fresh) {
        QVariantMap m{{"EUR", 1.0}};
        QString date;
        QXmlStreamReader x(d);
        while (!x.atEnd()) if (x.readNext() == QXmlStreamReader::StartElement && x.name() == u"Cube") {
            const auto a = x.attributes();
            if (a.hasAttribute("time")) date = a.value("time").toString();
            if (a.hasAttribute("currency")) m[a.value("currency").toString()] = a.value("rate").toDouble();
        }
        if (m.size() > 5) emit ratesReady(m, date, fresh);
        return m.size() > 5;
    };
    QFile f(cache);
    if (f.open(QIODevice::ReadOnly)) parse(f.readAll(), false);
    if (QFileInfo(cache).exists() && QFileInfo(cache).lastModified().secsTo(QDateTime::currentDateTime()) < 6 * 3600) return;
    static auto* net = new QNetworkAccessManager(this);
    QNetworkRequest q(QUrl("https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml"));
    q.setTransferTimeout(10000);
    auto* r = net->get(q);
    connect(r, &QNetworkReply::finished, this, [r, cache, parse] { r->deleteLater(); if (r->error()) return; const QByteArray d = r->readAll(); if (parse(d, true)) writeAtomic(cache, d); });
}

void Graph::paint(QPainter* p) {
    const qreal w = width(), h = height();
    p->setRenderHint(QPainter::Antialiasing);
    qreal mx = m_max;
    if (mx <= 0) { for (const auto* l : {&m_v, &m_v2}) for (const auto& v : *l) mx = qMax(mx, v.toDouble()); mx = mx > 0 ? mx * 1.15 : 1; }
    if (m_bars) {                                           // waveform: rounded bars around the middle
        const int n = m_v.size();
        if (!n) return;
        const qreal st = w / n, bw = qMax(1.0, st * 0.6);
        p->setPen(Qt::NoPen);
        for (int i = 0; i < n; i++) {
            const qreal bh = qMax(2.0, qMin(1.0, m_v[i].toDouble() / mx) * h);
            p->setBrush(m_played >= 0 && qreal(i) / n > m_played ? m_c2 : m_c);
            p->drawRoundedRect(QRectF(i * st, (h - bh) / 2, bw, bh), bw / 2, bw / 2);
        }
        return;
    }
    const auto draw = [&](const QVariantList& v, QColor c) {
        if (v.size() < 2) return;
        const qreal st = w / (m_n - 1);
        QPainterPath l;
        qreal x = w - (v.size() - 1) * st, py = 0;
        const qreal x0 = x;
        for (int i = 0; i < v.size(); i++, x += st) {
            const qreal y = h - 1 - qBound(0.0, v[i].toDouble() / mx, 1.0) * (h - 3);
            if (!i) l.moveTo(x, y); else l.cubicTo(x - st / 2, py, x - st / 2, y, x, y);
            py = y;
        }
        QPainterPath a = l;
        a.lineTo(w, h); a.lineTo(x0, h); a.closeSubpath();
        QLinearGradient g(0, 0, 0, h);
        QColor t = c; t.setAlphaF(0.38f); g.setColorAt(0, t); t.setAlphaF(0.04f); g.setColorAt(1, t);
        p->fillPath(a, g);
        p->setPen(QPen(c, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p->setBrush(Qt::NoBrush);
        p->drawPath(l);
    };
    draw(m_v2, m_c2);
    draw(m_v, m_c);
}
