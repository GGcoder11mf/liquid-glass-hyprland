#pragma once
// Weather: a small cache for answers from the weather service, and the map (outlines, a colour field, moving wind).
#include <QFutureWatcher>
#include <QImage>
#include <QQuickItem>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <memory>

class Wx : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
  public:
    Q_INVOKABLE QString read(const QString& key) const;       // "" when there is none
    Q_INVOKABLE double  age(const QString& key) const;        // seconds, huge when there is none
    Q_INVOKABLE void    write(const QString& key, const QString& text) const;
};

struct World;
class WxMap : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(double lat READ lat WRITE setLat NOTIFY viewChanged)
    Q_PROPERTY(double lon READ lon WRITE setLon NOTIFY viewChanged)
    Q_PROPERTY(double zoom READ zoom WRITE setZoom NOTIFY viewChanged)
    Q_PROPERTY(QString kind MEMBER m_layer WRITE setLayer NOTIFY layerChanged)
    Q_PROPERTY(double hour MEMBER m_hour WRITE setHour NOTIFY hourChanged)
    Q_PROPERTY(bool dark MEMBER m_dark WRITE setDark NOTIFY layerChanged)
    Q_PROPERTY(bool names MEMBER m_names NOTIFY layerChanged)
    Q_PROPERTY(double least MEMBER m_least CONSTANT)
  public:
    explicit WxMap(QQuickItem* p = nullptr);
    double lat() const; double lon() const; double zoom() const { return m_z; }
    void setLat(double v); void setLon(double v); void setZoom(double v);
    void setLayer(const QString& l); void setHour(double h); void setDark(bool d);
    // Points on an even grid, row after row from the south-west; each value list is points × hours.
    Q_INVOKABLE void    setField(double lat0, double lon0, double dLat, double dLon, int rows, int cols, int hours, const QVariantList& temp, const QVariantList& rain, const QVariantList& speed, const QVariantList& dir);
    Q_INVOKABLE void    clearField();
    Q_INVOKABLE bool    covers() const;                       // does the field reach over what is shown?
    Q_INVOKABLE QRectF  bounds(double more) const;            // lon, lat (south-west), width, height in degrees
    Q_INVOKABLE QPointF toItem(double lat, double lon) const;
    Q_INVOKABLE QPointF toGeo(double x, double y) const;      // (lon, lat)
    Q_INVOKABLE void    pan(double dx, double dy);
    Q_INVOKABLE void    zoomAt(double by, double x, double y);
    Q_INVOKABLE void    step(double dt);                      // moves the wind
    Q_INVOKABLE QVariantMap at(double lat, double lon) const; // temp, rain, speed, dir at the chosen hour
    Q_INVOKABLE static QVariantList stops(const QString& layer);      // [{ v, c }] for the legend
  signals:
    void viewChanged();
    void layerChanged();
    void hourChanged();
  protected:
    QSGNode* updatePaintNode(QSGNode* old, UpdatePaintNodeData*) override;
    void     geometryChange(const QRectF& n, const QRectF& o) override;
  private:
    struct Shot { QImage land, lines; QPointF c; double s = 0; };       // drawn around c (mercator, 0…1) at s pixels per world
    struct Dot { QPointF p[10]; int n = 0; float life = 0; };
    double scale() const { return 256 * std::pow(2.0, m_z); }
    void   redraw();
    void   look();
    bool   sample(double lat, double lon, float out[4]) const;            // temp, rain, u, v
    void   clampView();
    static Shot draw(std::shared_ptr<World> w, QPointF c, double s, QSize px, double dpr, bool dark, bool names);
    std::shared_ptr<World> m_world;
    QPointF m_c{0.7, 0.45};
    double  m_z = 5, m_hour = 0, m_least = 2;
    QString m_layer = "rain";
    bool    m_dark = true, m_names = true, m_again = false, m_newShot = false, m_newField = true;
    Shot    m_shot;
    QImage  m_field; QPointF m_fc; double m_fs = 0;
    QFutureWatcher<Shot> m_job;
    int     m_rows = 0, m_cols = 0, m_hours = 0; double m_la = 0, m_lo = 0, m_dla = 1, m_dlo = 1;
    std::vector<float> m_v[4];
    std::vector<Dot> m_dots;
};
