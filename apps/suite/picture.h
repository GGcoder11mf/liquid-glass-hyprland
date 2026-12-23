#pragma once
// An image being viewed or edited. Edits are applied to the full-resolution picture; the file changes only on save.
#include <QImage>
#include <QQuickItem>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
class Picture : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString path READ path NOTIFY changed)
    Q_PROPERTY(int w READ w NOTIFY changed)
    Q_PROPERTY(int h READ h NOTIFY changed)
    Q_PROPERTY(bool loading MEMBER m_loading NOTIFY changed)
    Q_PROPERTY(QString error MEMBER m_err NOTIFY changed)
    Q_PROPERTY(bool modified MEMBER m_mod NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
    Q_PROPERTY(QString format MEMBER m_fmt NOTIFY changed)
    Q_PROPERTY(bool animated MEMBER m_anim NOTIFY changed)
  public:
    explicit Picture(QQuickItem* p = nullptr);
    QString path() const { return m_path; }
    int     w() const { return m_img.width(); }
    int     h() const { return m_img.height(); }
    bool    canUndo() const { return !m_undo.isEmpty(); }
    bool    canRedo() const { return !m_redo.isEmpty(); }
    Q_INVOKABLE void        load(const QString& path);
    Q_INVOKABLE QStringList siblings(const QString& path) const;
    Q_INVOKABLE void        rotate(int deg);
    Q_INVOKABLE void        flip(bool horizontal);
    Q_INVOKABLE void        crop(qreal x, qreal y, qreal w, qreal h);
    Q_INVOKABLE void        resizeTo(int w, int h);
    Q_INVOKABLE void        adjust(qreal brightness, qreal contrast, qreal saturation, qreal warmth);
    Q_INVOKABLE void        preview(qreal brightness, qreal contrast, qreal saturation, qreal warmth);
    // pen marker line arrow rect oval text blur; points in picture pixels
    Q_INVOKABLE void        draw(const QString& tool, const QVariantList& pts, const QColor& c, qreal width, const QString& text = {});
    Q_INVOKABLE void        undo();
    Q_INVOKABLE void        redo();
    Q_INVOKABLE QString     save(const QString& path, int quality = 92);
    Q_INVOKABLE void        copy() const;
    Q_INVOKABLE QVariantMap info() const;
    Q_INVOKABLE static bool writable(const QString& path);
  signals:
    void changed();
    void loaded();
  protected:
    QSGNode* updatePaintNode(QSGNode*, UpdatePaintNodeData*) override;
  private:
    void step(const QImage& n);
    void fresh();
    static QImage tone(QImage, qreal, qreal, qreal, qreal);
    QImage m_img, m_show, m_small; QList<QImage> m_undo, m_redo; QString m_path, m_err, m_fmt; bool m_loading = false, m_mod = false, m_dirty = false, m_anim = false; int m_gen = 0;
};
