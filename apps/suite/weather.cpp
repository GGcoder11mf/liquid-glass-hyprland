#include "weather.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontMetricsF>
#include <QLocale>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QRandomGenerator>
#include <QSGGeometryNode>
#include <QSGSimpleTextureNode>
#include <QSGVertexColorMaterial>
#include <QSaveFile>
#include <QStandardPaths>
#include <QtConcurrentRun>
#include <QtEndian>
#include <cmath>

static QString cacheFile(const QString& key) {
    static const QString d = [] { QString p = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/macos-rice/weather"; QDir().mkpath(p); return p; }();
    QString k = key; for (auto& c : k) if (!c.isLetterOrNumber() && c != '-' && c != '.' && c != '_') c = '_';
    return d + "/" + k + ".json";
}
QString Wx::read(const QString& key) const { QFile f(cacheFile(key)); return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString(); }
double Wx::age(const QString& key) const { QFileInfo i(cacheFile(key)); return i.exists() ? i.lastModified().msecsTo(QDateTime::currentDateTime()) / 1000.0 : 1e12; }
void Wx::write(const QString& key, const QString& text) const { QSaveFile f(cacheFile(key)); if (f.open(QIODevice::WriteOnly)) { f.write(text.toUtf8()); f.commit(); } }

static double mx(double lon) { return lon / 360 + 0.5; }
static double my(double lat) { lat = std::clamp(lat, -84.0, 84.0); return 0.5 - std::log(std::tan(M_PI / 4 + lat * M_PI / 360)) / (2 * M_PI); }
static double lonOf(double x) { return (x - 0.5) * 360; }
static double latOf(double y) { return std::atan(std::exp((0.5 - y) * 2 * M_PI)) * 360 / M_PI - 90; }

struct World {
    struct Ring { std::vector<QPointF> p; QRectF box; };
    struct Town { QString name; QPointF p; int rank; };
    std::vector<Ring> land, lakes; std::vector<Town> towns;
    static std::shared_ptr<World> load() {
        auto w = std::make_shared<World>();
        // every country prescribes how its own outline is drawn; India's is the only one shipped besides the common one
        QFile f(QLocale::system().territory() == QLocale::India ? ":/qt/qml/Suite/world-in.map" : ":/qt/qml/Suite/world.map");
        if (!f.open(QIODevice::ReadOnly)) return w;
        const QByteArray d = qUncompress(f.readAll()); const uchar *p = reinterpret_cast<const uchar*>(d.constData()), *e = p + d.size();
        auto rings = [&](std::vector<Ring>& out) {
            quint32 n = qFromBigEndian<quint32>(p); p += 4;
            for (quint32 i = 0; i < n && p < e; i++) {
                quint32 m = qFromBigEndian<quint32>(p); p += 4; qint32 x = qFromBigEndian<qint32>(p), y = qFromBigEndian<qint32>(p + 4); p += 8;
                Ring r; r.p.reserve(m); double x0 = 9, x1 = -9, y0 = 9, y1 = -9;
                for (quint32 k = 0; k < m && p <= e; k++) {
                    if (k) {
                        const qint16 dx = qFromBigEndian<qint16>(p);
                        if (dx == -32768) { x = qFromBigEndian<qint32>(p + 2); y = qFromBigEndian<qint32>(p + 6); p += 10; } else { x += dx; y += qFromBigEndian<qint16>(p + 2); p += 4; }
                    }
                    const QPointF q(mx(x / 1000.0), my(y / 1000.0)); r.p.push_back(q);
                    x0 = std::min(x0, q.x()); x1 = std::max(x1, q.x()); y0 = std::min(y0, q.y()); y1 = std::max(y1, q.y());
                }
                r.box = QRectF(x0, y0, x1 - x0, y1 - y0); out.push_back(std::move(r));
            }
        };
        rings(w->land); rings(w->lakes);
        for (const auto& l : QString::fromUtf8(QByteArray(reinterpret_cast<const char*>(p), e - p)).split('\n')) {
            const auto c = l.split('\t'); if (c.size() == 4) w->towns.push_back({c[0], QPointF(mx(c[2].toDouble()), my(c[1].toDouble())), c[3].toInt()});
        }
        return w;
    }
};

WxMap::WxMap(QQuickItem* p) : QQuickItem(p) {
    setFlag(ItemHasContents); setClip(true);
    connect(&m_job, &QFutureWatcher<Shot>::finished, this, [this] {
        m_shot = m_job.result(); m_newShot = true; update();
        if (m_again) { m_again = false; redraw(); }
    });
    connect(this, &WxMap::layerChanged, this, [this] { look(); redraw(); });
    static std::weak_ptr<World> shared;                       // both maps draw the same one
    m_world = shared.lock();
    if (!m_world) {
        auto* w = new QFutureWatcher<std::shared_ptr<World>>(this);
        connect(w, &QFutureWatcherBase::finished, this, [this, w] { m_world = w->result(); shared = m_world; w->deleteLater(); redraw(); });
        w->setFuture(QtConcurrent::run(&World::load));
    }
}
double WxMap::lat() const { return latOf(m_c.y()); }
double WxMap::lon() const { return lonOf(m_c.x()); }
void WxMap::clampView() {
    m_z = std::clamp(m_z, m_least, 9.0);
    const double hh = height() / 2 / scale(), hw = width() / 2 / scale();
    m_c.setY(hh * 2 >= 1 ? 0.5 : std::clamp(m_c.y(), hh, 1 - hh)); m_c.setX(hw * 2 >= 1 ? 0.5 : std::clamp(m_c.x(), hw, 1 - hw));
}
void WxMap::look() { m_newField = true; update(); }
void WxMap::setLat(double v) { const double y = my(v); if (qFuzzyCompare(y, m_c.y())) return; m_c.setY(y); clampView(); redraw(); look(); emit viewChanged(); }
void WxMap::setLon(double v) { const double x = mx(v); if (qFuzzyCompare(x, m_c.x())) return; m_c.setX(x); clampView(); redraw(); look(); emit viewChanged(); }
void WxMap::setZoom(double v) { if (qFuzzyCompare(v, m_z)) return; m_z = v; clampView(); redraw(); look(); emit viewChanged(); }
void WxMap::setLayer(const QString& l) { if (l == m_layer) return; m_layer = l; m_dots.clear(); emit layerChanged(); }
void WxMap::setDark(bool d) { if (d == m_dark) return; m_dark = d; emit layerChanged(); }
void WxMap::setHour(double h) { if (h == m_hour) return; m_hour = h; look(); emit hourChanged(); }
void WxMap::geometryChange(const QRectF& n, const QRectF& o) { QQuickItem::geometryChange(n, o); if (n.size() != o.size()) { clampView(); redraw(); look(); emit viewChanged(); } }
void WxMap::pan(double dx, double dy) { m_c -= QPointF(dx, dy) / scale(); clampView(); redraw(); look(); emit viewChanged(); }
void WxMap::zoomAt(double by, double x, double y) {
    const QPointF off(x - width() / 2, y - height() / 2), g = m_c + off / scale();
    m_z = std::clamp(m_z + by, m_least, 9.0); m_c = g - off / scale(); clampView(); redraw(); look(); emit viewChanged();
}
QPointF WxMap::toItem(double la, double lo) const { return (QPointF(mx(lo), my(la)) - m_c) * scale() + QPointF(width() / 2, height() / 2); }
QPointF WxMap::toGeo(double x, double y) const { const QPointF p = m_c + QPointF(x - width() / 2, y - height() / 2) / scale(); return {lonOf(p.x()), latOf(p.y())}; }
QRectF WxMap::bounds(double more) const {
    const double hw = width() / 2 / scale() * more, hh = height() / 2 / scale() * more;
    const double a = std::max(-180.0, lonOf(m_c.x() - hw)), b = std::min(180.0, lonOf(m_c.x() + hw)), s = latOf(std::min(1.0, m_c.y() + hh)), n = latOf(std::max(0.0, m_c.y() - hh));
    return {a, s, b - a, n - s};
}
bool WxMap::covers() const {
    if (!m_rows) return false;
    const QRectF b = bounds(1), f(m_lo, m_la, m_dlo * (m_cols - 1), m_dla * (m_rows - 1));
    return b.x() >= f.x() - 0.01 && b.y() >= f.y() - 0.01 && b.x() + b.width() <= f.x() + f.width() + 0.01 && b.y() + b.height() <= f.y() + f.height() + 0.01 && f.width() < b.width() * 4;
}
void WxMap::clearField() { m_rows = 0; look(); }
void WxMap::setField(double la, double lo, double dla, double dlo, int rows, int cols, int hours, const QVariantList& t, const QVariantList& r, const QVariantList& s, const QVariantList& d) {
    const qsizetype n = qsizetype(rows) * cols * hours;
    if (t.size() != n || r.size() != n || s.size() != n || d.size() != n || rows < 2 || cols < 2) return;
    m_la = la; m_lo = lo; m_dla = dla; m_dlo = dlo; m_rows = rows; m_cols = cols; m_hours = hours;
    for (auto& v : m_v) v.resize(n);
    for (qsizetype i = 0; i < n; i++) {
        m_v[0][i] = t[i].toFloat(); m_v[1][i] = r[i].toFloat();
        const double a = d[i].toDouble() * M_PI / 180, k = s[i].toDouble();
        m_v[2][i] = -k * std::sin(a); m_v[3][i] = -k * std::cos(a);          // where it blows to: east, north
    }
    m_dots.clear(); look();
}
bool WxMap::sample(double la, double lo, float out[4]) const {
    if (!m_rows) return false;
    double y = (la - m_la) / m_dla, x = (lo - m_lo) / m_dlo;
    if (x < -0.5 || y < -0.5 || x > m_cols - 0.5 || y > m_rows - 0.5) return false;
    x = std::clamp(x, 0.0, m_cols - 1.0); y = std::clamp(y, 0.0, m_rows - 1.0);
    const int ix = std::min(int(x), m_cols - 2), iy = std::min(int(y), m_rows - 2); const float fx = x - ix, fy = y - iy;
    const double h = std::clamp(m_hour, 0.0, m_hours - 1.0); const int h0 = int(h), h1 = std::min(h0 + 1, m_hours - 1); const float fh = h - h0;
    // cubic B-spline: no seams between grid cells
    auto w = [](float f, float* o) { const float g = 1 - f; o[0] = g * g * g / 6; o[1] = (3 * f * f * f - 6 * f * f + 4) / 6; o[2] = (3 * g * g * g - 6 * g * g + 4) / 6; o[3] = f * f * f / 6; };
    float wx[4], wy[4]; w(fx, wx); w(fy, wy);
    for (int k = 0; k < 4; k++) out[k] = 0;
    for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) {
        const int c = std::clamp(iy + j - 1, 0, m_rows - 1) * m_cols + std::clamp(ix + i - 1, 0, m_cols - 1); const float q = wx[i] * wy[j];
        for (int k = 0; k < 4; k++) out[k] += q * (m_v[k][c * m_hours + h0] * (1 - fh) + m_v[k][c * m_hours + h1] * fh);
    }
    return true;
}
QVariantMap WxMap::at(double la, double lo) const {
    float v[4]; if (!sample(la, lo, v)) return {};
    double d = std::atan2(-v[2], -v[3]) * 180 / M_PI; if (d < 0) d += 360;
    return {{"temp", v[0]}, {"rain", v[1]}, {"speed", std::hypot(v[2], v[3])}, {"dir", d}};
}

struct Stop { float v; int r, g, b, a; };
static const std::vector<Stop>& table(const QString& l) {
    static const std::vector<Stop> temp{{-30, 118, 42, 160, 190}, {-15, 84, 82, 214, 190}, {-5, 58, 132, 240, 185}, {5, 64, 188, 236, 180}, {13, 84, 208, 160, 175}, {20, 168, 216, 86, 175}, {26, 250, 206, 60, 180}, {32, 252, 146, 40, 190}, {38, 238, 72, 44, 200}, {46, 160, 24, 60, 210}};
    static const std::vector<Stop> rain{{0.05, 90, 170, 255, 0}, {0.25, 96, 178, 255, 110}, {1, 60, 132, 250, 170}, {2.5, 70, 84, 232, 195}, {6, 138, 66, 224, 210}, {12, 226, 62, 170, 220}, {25, 255, 96, 84, 230}};
    static const std::vector<Stop> wind{{0, 70, 110, 190, 60}, {12, 66, 150, 220, 100}, {25, 60, 196, 184, 130}, {40, 150, 208, 80, 155}, {60, 250, 190, 56, 175}, {85, 244, 100, 60, 195}, {120, 196, 50, 150, 210}};
    return l == "temp" ? temp : l == "wind" ? wind : rain;
}
static QRgb colour(const std::vector<Stop>& t, float v) {           // premultiplied
    if (v <= t.front().v) { const auto& s = t.front(); return qPremultiply(qRgba(s.r, s.g, s.b, s.a)); }
    for (size_t i = 1; i < t.size(); i++) if (v <= t[i].v) {
        const auto &a = t[i - 1], &b = t[i]; const float f = (v - a.v) / (b.v - a.v);
        return qPremultiply(qRgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, a.a + (b.a - a.a) * f));
    }
    const auto& s = t.back(); return qPremultiply(qRgba(s.r, s.g, s.b, s.a));
}
QVariantList WxMap::stops(const QString& l) {
    QVariantList o; for (const auto& s : table(l)) o << QVariantMap{{"v", s.v}, {"c", QColor(s.r, s.g, s.b)}}; return o;
}

WxMap::Shot WxMap::draw(std::shared_ptr<World> w, QPointF c, double s, QSize px, double dpr, bool dark, bool names) {
    Shot o; o.c = c; o.s = s;
    const QSizeF sz = QSizeF(px) / dpr; const QRectF view(c.x() - sz.width() / 2 / s, c.y() - sz.height() / 2 / s, sz.width() / s, sz.height() / s);
    auto path = [&](const World::Ring& r) {
        QPainterPath p; QPointF last; bool first = true; const QPointF half(sz.width() / 2, sz.height() / 2);
        for (const auto& q : r.p) {
            const QPointF a = (q - c) * s + half;
            if (first) { p.moveTo(a); last = a; first = false; } else if (std::abs(a.x() - last.x()) + std::abs(a.y() - last.y()) > 0.9) { p.lineTo(a); last = a; }
        }
        p.closeSubpath(); return p;
    };
    auto fresh = [&] { QImage i(px, QImage::Format_ARGB32_Premultiplied); i.setDevicePixelRatio(dpr); i.fill(Qt::transparent); return i; };
    o.land = fresh(); o.lines = fresh();
    const QColor sea = dark ? QColor(16, 26, 42) : QColor(164, 204, 232), land = dark ? QColor(44, 52, 60) : QColor(238, 240, 232), edge = dark ? QColor(255, 255, 255, 96) : QColor(40, 60, 80, 120);
    std::vector<QPainterPath> l, k; const double tiny = 2 / s;
    for (const auto& r : w->land) if (r.box.intersects(view) && (r.box.width() > tiny || r.box.height() > tiny)) l.push_back(path(r));
    for (const auto& r : w->lakes) if (r.box.intersects(view) && r.box.width() > tiny * 2) k.push_back(path(r));
    { QPainter p(&o.land); p.setRenderHint(QPainter::Antialiasing); p.fillRect(QRectF(QPointF(), sz), sea);
      p.setPen(QPen(land, 1)); p.setBrush(land); for (const auto& a : l) p.drawPath(a);
      p.setPen(Qt::NoPen); p.setBrush(sea); for (const auto& a : k) p.drawPath(a); }
    { QPainter p(&o.lines); p.setRenderHint(QPainter::Antialiasing); p.setPen(QPen(edge, 0.9)); for (const auto& a : l) p.drawPath(a);
      if (names) {
        QFont f("Inter Variable"); std::vector<QRectF> used; const double z = std::log2(s / 256);
        for (const auto& t : w->towns) {
            if (t.rank > z * 1.45 - 3.4 || !view.contains(t.p)) continue;
            const QPointF a = (t.p - c) * s + QPointF(sz.width() / 2, sz.height() / 2);
            f.setPixelSize(t.rank <= 1 ? 12 : 11); f.setWeight(t.rank <= 2 ? QFont::DemiBold : QFont::Medium);
            QRectF b = QFontMetricsF(f).boundingRect(t.name); b.moveTo(a.x() + 7, a.y() - b.height() / 2); const QRectF room = b.adjusted(-14, -5, 6, 5);
            if (std::any_of(used.begin(), used.end(), [&](const QRectF& u) { return u.intersects(room); })) continue;
            used.push_back(room);
            QPainterPath tp; tp.addText(b.x(), a.y() + QFontMetricsF(f).capHeight() / 2, f, t.name); tp.addEllipse(a, 2.2, 2.2);
            p.strokePath(tp, QPen(dark ? QColor(0, 0, 0, 150) : QColor(255, 255, 255, 200), 2.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); p.fillPath(tp, dark ? QColor(255, 255, 255, 225) : QColor(20, 26, 34, 225));
        }
      } }
    return o;
}
void WxMap::redraw() {
    if (!m_world || width() < 8 || height() < 8) return;
    // a picture half a view larger on every side; while the map moves it is only shifted, so moving costs nothing
    const double k = m_shot.s ? scale() / m_shot.s : 0; const QPointF off = (m_c - m_shot.c) * scale();
    const bool enough = m_shot.s && k > 0.8 && k < 1.25 && std::abs(off.x()) + width() / 2 < width() * k && std::abs(off.y()) + height() / 2 < height() * k;
    if (enough && k > 0.999 && k < 1.001 && !m_shot.land.isNull() && sender() != this && m_shot.land.deviceIndependentSize() == QSizeF(std::ceil(width() * 2), std::ceil(height() * 2)) && m_shot.land.text("look") == QString::number(m_dark * 2 + m_names)) return;
    if (m_job.isRunning()) { m_again = true; return; }
    const double dpr = window() ? window()->effectiveDevicePixelRatio() : 1; const QSize px = (QSizeF(std::ceil(width() * 2), std::ceil(height() * 2)) * dpr).toSize();
    m_job.setFuture(QtConcurrent::run([w = m_world, c = m_c, s = scale(), px, dpr, d = m_dark, n = m_names] { auto o = draw(w, c, s, px, dpr, d, n); o.land.setText("look", QString::number(d * 2 + n)); return o; }));
}

void WxMap::step(double dt) {
    if (!m_rows || m_layer != "wind") return;
    const double s = scale(); const int want = std::clamp(int(width() * height() / 620), 120, 1100); auto* rnd = QRandomGenerator::global();
    if (int(m_dots.size()) != want) m_dots.resize(want);
    const double hw = width() / 2 / s * 1.05, hh = height() / 2 / s * 1.05; dt = std::min(dt, 0.05);
    for (auto& d : m_dots) {
        d.life -= dt;
        float v[4]; const QPointF h = d.p[0];
        if (d.n == 0 || d.life <= 0 || std::abs(h.x() - m_c.x()) > hw || std::abs(h.y() - m_c.y()) > hh || !sample(latOf(h.y()), lonOf(h.x()), v)) {
            d.p[0] = m_c + QPointF((rnd->generateDouble() * 2 - 1) * hw, (rnd->generateDouble() * 2 - 1) * hh); d.n = 1; d.life = 1.2 + rnd->generateDouble() * 2.6; continue;
        }
        if (d.n < 2 || std::hypot(d.p[0].x() - d.p[1].x(), d.p[0].y() - d.p[1].y()) * s > 5) {       // a new piece of the trail every 5 px
            for (int i = std::min(d.n, 9); i > 0; i--) d.p[i] = d.p[i - 1];
            d.n = std::min(d.n + 1, 10);
        }
        d.p[0] = h + QPointF(v[2], -v[3]) * (dt * 3.0 / s);                // 10 km/h moves 26 px a second
    }
    update();
}

namespace {
struct Root : QSGNode { QSGSimpleTextureNode *land = nullptr, *field = nullptr, *lines = nullptr; QSGGeometryNode* wind = nullptr; };
}
QSGNode* WxMap::updatePaintNode(QSGNode* old, UpdatePaintNodeData*) {
    auto* r = static_cast<Root*>(old);
    if (m_shot.land.isNull() || width() < 1) { delete r; m_newShot = true; m_newField = true; return nullptr; }
    if (!r) { r = new Root; m_newShot = m_newField = true; }
    const double s = scale(); const QPointF half(width() / 2, height() / 2);
    auto tex = [&](QSGSimpleTextureNode*& n, const QImage& i, QSGNode* before) {
        if (!n) { n = new QSGSimpleTextureNode; n->setOwnsTexture(true); n->setFiltering(QSGTexture::Linear); if (before) r->insertChildNodeBefore(n, before); else r->appendChildNode(n); }
        n->setTexture(window()->createTextureFromImage(i, QQuickWindow::TextureHasAlphaChannel));
    };
    if (m_newShot) { tex(r->land, m_shot.land, r->firstChild()); tex(r->lines, m_shot.lines, nullptr); m_newShot = false; if (r->wind) { r->removeChildNode(r->wind); r->appendChildNode(r->wind); } }
    const QSizeF z = m_shot.land.deviceIndependentSize() * (s / m_shot.s); const QPointF at = (m_shot.c - m_c) * s + half - QPointF(z.width() / 2, z.height() / 2);
    r->land->setRect(QRectF(at, z)); r->lines->setRect(QRectF(at, z));
    if (m_newField) {
        m_newField = false;
        if (m_rows) {
            const int st = 7, w = int(width()) / st + 2, h = int(height()) / st + 2; QImage f(w, h, QImage::Format_ARGB32_Premultiplied); const auto& t = table(m_layer);
            for (int y = 0; y < h; y++) {
                auto* l = reinterpret_cast<QRgb*>(f.scanLine(y)); const double la = latOf(m_c.y() + ((y + 0.5) * st - height() / 2) / s);
                for (int x = 0; x < w; x++) { float v[4]; const double lo = lonOf(m_c.x() + ((x + 0.5) * st - width() / 2) / s); l[x] = sample(la, lo, v) ? colour(t, m_layer == "temp" ? v[0] : m_layer == "wind" ? std::hypot(v[2], v[3]) : v[1]) : 0; }
            }
            tex(r->field, f, r->lines); r->field->setRect(0, 0, w * st, h * st);
        } else if (r->field) { r->removeChildNode(r->field); delete r->field; r->field = nullptr; }
    }
    if (m_layer == "wind" && m_rows && !m_dots.empty()) {
        if (!r->wind) {
            r->wind = new QSGGeometryNode; auto* g = new QSGGeometry(QSGGeometry::defaultAttributes_ColoredPoint2D(), 0); g->setDrawingMode(QSGGeometry::DrawTriangles); g->setVertexDataPattern(QSGGeometry::StreamPattern);
            r->wind->setGeometry(g); r->wind->setMaterial(new QSGVertexColorMaterial); r->wind->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial); r->appendChildNode(r->wind);
        }
        int n = 0; for (const auto& d : m_dots) n += std::max(0, d.n - 1) * 12;
        auto* g = r->wind->geometry(); g->allocate(n); auto* v = g->vertexDataAsColoredPoint2D(); const int ink = m_dark ? 255 : 30;
        for (const auto& d : m_dots) {
            const float fade = std::min(1.0f, d.life * 2);
            for (int i = 0; i + 1 < d.n; i++) {
                const QPointF a = (d.p[i] - m_c) * s + half, b = (d.p[i + 1] - m_c) * s + half; QPointF t = b - a; const double L = std::hypot(t.x(), t.y());
                const QPointF o = L > 1e-3 ? QPointF(-t.y(), t.x()) / L * 1.35 : QPointF();
                const uchar A = 215 * fade * (1 - i / 9.5f), B = 215 * fade * (1 - (i + 1) / 9.5f), ca = ink * A / 255, cb = ink * B / 255;
                auto put = [&](QPointF q, uchar c, uchar al) { (v++)->set(q.x(), q.y(), c, c, c, al); };
                for (const int side : {1, -1}) { const QPointF e = o * side; put(a, ca, A); put(b, cb, B); put(a + e, 0, 0); put(a + e, 0, 0); put(b, cb, B); put(b + e, 0, 0); }
            }
        }
        r->wind->markDirty(QSGNode::DirtyGeometry);
    } else if (r->wind) { r->removeChildNode(r->wind); delete r->wind; r->wind = nullptr; }
    return r;
}
