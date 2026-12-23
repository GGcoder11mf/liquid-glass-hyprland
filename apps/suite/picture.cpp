#include "picture.h"
#include "suite.h"
#include <QBuffer>
#include <QClipboard>
#include <QCollator>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImageReader>
#include <QImageWriter>
#include <QMimeDatabase>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QSGImageNode>
#include <QtConcurrent>
#include <cmath>
#include <numeric>
Picture::Picture(QQuickItem* p) : QQuickItem(p) { setFlag(ItemHasContents); QImageReader::setAllocationLimit(1024); }
void Picture::load(const QString& path) {
    const int g = ++m_gen;
    m_loading = true; m_err.clear(); m_path = path; m_mod = false; m_undo.clear(); m_redo.clear();
    emit changed();
    struct R { QImage i; QString e, f; bool a = false; };
    QtConcurrent::run([path] {
        R r;
        QImageReader x(path);
        x.setAutoTransform(true);
        x.setDecideFormatFromContent(true);
        r.f = QString::fromLatin1(x.format()).toUpper();
        r.a = x.supportsAnimation() && x.imageCount() != 1 && (r.f == "GIF" || r.f == "WEBP" || r.f == "APNG" || r.f == "ANI");
        if (x.format() == "svg" || x.format() == "svgz") { QSize s = x.size(); if (s.isValid()) x.setScaledSize(s * qMax(1.0, 2000.0 / qMax(s.width(), s.height()))); }
        r.i = x.read();
        if (r.i.isNull()) r.e = x.errorString();
        else if (r.i.format() != QImage::Format_ARGB32_Premultiplied && r.i.format() != QImage::Format_RGB32) r.i = r.i.convertToFormat(r.i.hasAlphaChannel() ? QImage::Format_ARGB32_Premultiplied : QImage::Format_RGB32);
        return r;
    }).then(this, [this, g](R r) { if (g != m_gen) return; m_loading = false; m_img = r.i; m_err = r.e; m_fmt = r.f; m_anim = r.a; fresh(); emit loaded(); });
}
void Picture::fresh() { m_show = m_img; m_dirty = true; update(); emit changed(); }
QSGNode* Picture::updatePaintNode(QSGNode* o, UpdatePaintNodeData*) {
    auto* n = static_cast<QSGImageNode*>(o);
    if (m_show.isNull()) { delete n; return nullptr; }
    if (!n) { n = window()->createImageNode(); n->setOwnsTexture(true); m_dirty = true; }
    if (m_dirty) {
        // pictures bigger than the GPU allows are shown smaller; editing still uses the full size
        QImage s = m_show;
        const int lim = 8192;
        if (s.width() > lim || s.height() > lim) s = s.scaled(lim, lim, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        n->setTexture(window()->createTextureFromImage(s, QQuickWindow::TextureHasMipmaps));
        m_dirty = false;
    }
    const bool big = width() > m_show.width() * 3;                         // crisp pixels when zoomed far in
    n->setFiltering(big ? QSGTexture::Nearest : QSGTexture::Linear);
    n->setMipmapFiltering(QSGTexture::Linear);
    n->setRect(boundingRect());
    return n;
}
QStringList Picture::siblings(const QString& p) const {
    static const QStringList g = [] { QStringList l; for (const auto& f : QImageReader::supportedImageFormats()) if (f != "pdf") l << "*." + QString::fromLatin1(f); return l; }();
    auto l = QFileInfo(p).dir().entryInfoList(g, QDir::Files);
    QCollator c; c.setNumericMode(true); c.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(l.begin(), l.end(), [&](const QFileInfo& a, const QFileInfo& b) { return c.compare(a.fileName(), b.fileName()) < 0; });
    QStringList r; for (const auto& i : l) r << i.absoluteFilePath();
    return r;
}
void Picture::step(const QImage& n) { m_undo << m_img; while (m_undo.size() > 12) m_undo.removeFirst(); m_redo.clear(); m_img = n; m_mod = true; fresh(); }
void Picture::undo() { if (m_undo.isEmpty()) return; m_redo << m_img; m_img = m_undo.takeLast(); m_mod = !m_undo.isEmpty(); fresh(); }
void Picture::redo() { if (m_redo.isEmpty()) return; m_undo << m_img; m_img = m_redo.takeLast(); m_mod = true; fresh(); }
void Picture::rotate(int d) { if (!m_img.isNull()) step(m_img.transformed(QTransform().rotate(d))); }
void Picture::flip(bool h) { if (!m_img.isNull()) step(m_img.flipped(h ? Qt::Horizontal : Qt::Vertical)); }
void Picture::crop(qreal x, qreal y, qreal w, qreal h) { const QRect r = QRectF(x, y, w, h).toRect() & m_img.rect(); if (r.width() > 0 && r.height() > 0) step(m_img.copy(r)); }
void Picture::resizeTo(int w, int h) { if (w > 0 && h > 0 && qint64(w) * h < 200'000'000) step(m_img.scaled(w, h, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)); }
QImage Picture::tone(QImage i, qreal b, qreal c, qreal s, qreal t) {
    const bool alpha = i.hasAlphaChannel();
    if (alpha) i = i.convertToFormat(QImage::Format_ARGB32); else i.detach();
    uchar lr[256], lg[256], lb[256];
    const qreal k = c >= 0 ? 1 + c * 1.5 : 1 + c * 0.8;
    for (int v = 0; v < 256; v++) { const auto f = [&](qreal m) { const qreal x = std::pow(v / 255.0, std::pow(2.0, -b * 1.3)); return uchar(qBound(0.0, ((x - 0.5) * k + 0.5) * m * 255 + 0.5, 255.0)); }; lr[v] = f(1 + t * 0.18); lg[v] = f(1); lb[v] = f(1 - t * 0.18); }
    const int sat = int((1 + s) * 256), W = i.width();
    QVector<int> rows(i.height()); std::iota(rows.begin(), rows.end(), 0);
    uchar* bits = i.bits(); const qsizetype bl = i.bytesPerLine();
    QtConcurrent::blockingMap(rows, [&](int y) {
        auto* p = reinterpret_cast<QRgb*>(bits + y * bl);
        for (int x = 0; x < W; x++) {
            int r = lr[qRed(p[x])], g = lg[qGreen(p[x])], u = lb[qBlue(p[x])];
            if (sat != 256) { const int l = (r * 77 + g * 151 + u * 28) >> 8; r = qBound(0, l + ((r - l) * sat >> 8), 255); g = qBound(0, l + ((g - l) * sat >> 8), 255); u = qBound(0, l + ((u - l) * sat >> 8), 255); }
            p[x] = qRgba(r, g, u, qAlpha(p[x]));
        }
    });
    return alpha ? i.convertToFormat(QImage::Format_ARGB32_Premultiplied) : i;
}
void Picture::preview(qreal b, qreal c, qreal s, qreal t) {                // sliders stay smooth: work on a screen-sized copy
    if (m_img.isNull()) return;
    if (m_small.cacheKey() == 0 || m_small.text("k") != QString::number(m_img.cacheKey())) { m_small = m_img.width() > 1600 || m_img.height() > 1600 ? m_img.scaled(1600, 1600, Qt::KeepAspectRatio, Qt::SmoothTransformation) : m_img.copy(); m_small.setText("k", QString::number(m_img.cacheKey())); }
    m_show = b || c || s || t ? tone(m_small, b, c, s, t) : m_img;
    m_dirty = true; update();
}
void Picture::adjust(qreal b, qreal c, qreal s, qreal t) { if (b || c || s || t) step(tone(m_img, b, c, s, t)); else fresh(); }
void Picture::draw(const QString& tool, const QVariantList& v, const QColor& col, qreal w, const QString& text) {
    QPolygonF p; for (const auto& x : v) p << x.toPointF();
    if (p.isEmpty() || m_img.isNull()) return;
    QImage n = m_img.copy();
    const QRectF r = QRectF(p.first(), p.last()).normalized();
    if (tool == "blur") {                                                   // mosaic: can't be undone by whoever gets the picture
        const QRect a = r.toRect() & n.rect();
        if (a.isEmpty()) return;
        const int cell = qMax(8, qMin(a.width(), a.height()) / 6);
        const QImage s = n.copy(a).scaled(qMax(1, a.width() / cell), qMax(1, a.height() / cell), Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        QPainter g(&n); g.drawImage(a, s); g.end();
        return step(n);
    }
    QPainter g(&n);
    g.setRenderHint(QPainter::Antialiasing);
    QColor c = col;
    if (tool == "marker") { c.setAlphaF(0.4f); w *= 4; g.setCompositionMode(QPainter::CompositionMode_Multiply); }
    g.setPen(QPen(c, w, Qt::SolidLine, tool == "marker" ? Qt::FlatCap : Qt::RoundCap, Qt::RoundJoin));
    if (tool == "pen" || tool == "marker") {
        QPainterPath q(p.first());
        for (int i = 1; i + 1 < p.size(); i++) q.quadTo(p[i], (p[i] + p[i + 1]) / 2);
        q.lineTo(p.last() + (p.size() == 1 ? QPointF(0.01, 0) : QPointF()));
        g.drawPath(q);
    } else if (tool == "line") g.drawLine(p.first(), p.last());
    else if (tool == "arrow") {
        const QLineF l(p.last(), p.first());
        const qreal hd = qMax(w * 4, 10.0), an = std::atan2(l.dy(), l.dx());
        g.drawLine(p.first(), p.last() + QPointF(std::cos(an), std::sin(an)) * hd * 0.6);
        QPolygonF t{p.last(), p.last() + QPointF(std::cos(an + 0.45), std::sin(an + 0.45)) * hd, p.last() + QPointF(std::cos(an - 0.45), std::sin(an - 0.45)) * hd};
        g.setBrush(c); g.setPen(QPen(c, w * 0.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); g.drawPolygon(t);
    } else if (tool == "rect") g.drawRoundedRect(r, w, w);
    else if (tool == "oval") g.drawEllipse(r);
    else if (tool == "text") {
        QFont f("Inter Variable"); f.setPixelSize(qMax(8, int(w * 7))); f.setWeight(QFont::DemiBold);
        QPainterPath t; qreal y = p.first().y() + f.pixelSize();
        for (const auto& l : text.split('\n')) { t.addText(QPointF(p.first().x(), y), f, l); y += f.pixelSize() * 1.25; }
        g.strokePath(t, QPen(c.lightnessF() > 0.6 ? QColor(0, 0, 0, 120) : QColor(255, 255, 255, 170), f.pixelSize() * 0.12, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        g.fillPath(t, c);
    }
    g.end();
    step(n);
}
bool Picture::writable(const QString& p) { return QImageWriter::supportedImageFormats().contains(QFileInfo(p).suffix().toLower().toLatin1()); }
QString Picture::save(const QString& to, int q) {
    const QByteArray f = QFileInfo(to).suffix().toLower().toLatin1();
    if (!writable(to)) return QString("Pictures can’t be saved as “%1”. Use PNG, JPEG or WebP.").arg(QString::fromLatin1(f));
    QByteArray b; QBuffer d(&b); d.open(QIODevice::WriteOnly);
    QImageWriter w(&d, f); w.setQuality(q);
    QImage i = m_img;
    if ((f == "jpg" || f == "jpeg" || f == "bmp") && i.hasAlphaChannel()) { QImage n(i.size(), QImage::Format_RGB32); n.fill(Qt::white); QPainter g(&n); g.drawImage(0, 0, i); g.end(); i = n; }
    if (!w.write(i)) return w.errorString();
    QString e;
    if (!writeAtomic(to, b, &e)) return e;
    m_path = to; m_mod = false; m_undo.clear(); m_redo.clear(); m_fmt = QString::fromLatin1(f).toUpper();
    emit changed();
    return {};
}
void Picture::copy() const { QGuiApplication::clipboard()->setImage(m_img); }
QVariantMap Picture::info() const { const QFileInfo i(m_path); QImageReader r(m_path); QVariantMap t; for (const auto& k : r.textKeys()) t[k] = r.text(k); return {{"name", i.fileName()}, {"size", double(i.size())}, {"time", i.lastModified()}, {"mime", QMimeDatabase().mimeTypeForFile(m_path).comment()}, {"dpi", qRound(m_img.dotsPerMeterX() * 0.0254)}, {"text", t}}; }
