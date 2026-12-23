#pragma once
// Things every app in the suite needs: state folder, folders listing for the file picker, windows, icons.
#include <QMimeDatabase>
#include <QUrl>
#include <QFileInfo>
#include <QObject>
#include <QQuickPaintedItem>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include "calc.h"

QString stateDir();                                         // ~/.local/state/macos (or $MACOS_STATE)
bool    writeAtomic(const QString& path, const QByteArray& data, QString* err = nullptr);   // keeps mode, xattrs and symlinks
QString uniquePath(const QString& dir, const QString& base, const QString& ext);
inline QString selfPath() { return QFileInfo(QStringLiteral("/proc/self/exe")).symLinkTarget(); }   // the real rice-suite, not the link it was started by

class Sys : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QStringList args READ args CONSTANT)
  public:
    static QStringList& argList() { static QStringList a; return a; }
    QStringList args() const { return argList(); }
    Q_INVOKABLE void         raise(const QString& appId);
    Q_INVOKABLE void         hypr(const QString& lua);      // dispatch on the current window
    Q_INVOKABLE QVariantList places() const;
    Q_INVOKABLE QVariantMap  list(const QString& dir, const QStringList& globs, bool hidden) const;
    Q_INVOKABLE QString      dirName(const QString& p) const;
    Q_INVOKABLE QString      baseName(const QString& p) const;
    Q_INVOKABLE QString      folder(const QString& which) const;      // documents pictures music movies downloads home
    Q_INVOKABLE bool         exists(const QString& p) const;
    Q_INVOKABLE bool         mkdir(const QString& p);
    Q_INVOKABLE QString      local(const QString& urlOrPath) const;
    Q_INVOKABLE QUrl         url(const QString& path) const;
    Q_INVOKABLE bool         trash(const QString& p);
    Q_INVOKABLE void         copyFiles(const QStringList& paths);
    Q_INVOKABLE void         answer(const QString& json);              // what a small question window prints before it goes; empty: nothing chosen
    Q_INVOKABLE void         reveal(const QString& path);
    // calculator
    Q_INVOKABLE QVariantMap  calc(const QString& e, bool deg, double ansHi, const QString& ans, const QVariantMap& vars) const;
    Q_INVOKABLE QVariantMap  plot(const QString& e, double x0, double x1, int n, bool deg) const;      // { ok, error, y: [n values, NaN where undefined] }
    Q_INVOKABLE QVariantMap  icalc(const QString& e, int base, int bits, bool sg, const QString& ansHex) const;
    Q_INVOKABLE QString      num(double v, int digits = 10) const { return Calc::format(v, digits); }
    Q_INVOKABLE void         rates();                       // ECB reference rates → ratesReady
  signals:
    void ratesReady(const QVariantMap& perEuro, const QString& date, bool fresh);
};

// anti-aliased area chart; values are 0…max, newest last
class Graph : public QQuickPaintedItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList values MEMBER m_v NOTIFY changed)
    Q_PROPERTY(QVariantList values2 MEMBER m_v2 NOTIFY changed)
    Q_PROPERTY(QColor color MEMBER m_c NOTIFY changed)
    Q_PROPERTY(QColor color2 MEMBER m_c2 NOTIFY changed)
    Q_PROPERTY(qreal max MEMBER m_max NOTIFY changed)
    Q_PROPERTY(int count MEMBER m_n NOTIFY changed)
    Q_PROPERTY(bool bars MEMBER m_bars NOTIFY changed)
    Q_PROPERTY(qreal played MEMBER m_played NOTIFY changed)
  public:
    Graph(QQuickItem* p = nullptr) : QQuickPaintedItem(p) { setAntialiasing(true); connect(this, &Graph::changed, this, [this] { update(); }); }
    void paint(QPainter*) override;
  signals:
    void changed();
  private:
    QVariantList m_v, m_v2; QColor m_c, m_c2; qreal m_max = 0, m_played = -1; int m_n = 60; bool m_bars = false;
};

// image://icon/NAME: icons of installed apps
#include <QIcon>
#include <QQuickImageProvider>
class IconProvider : public QQuickImageProvider {
  public:
    IconProvider() : QQuickImageProvider(Pixmap) {}
    QPixmap requestPixmap(const QString& id, QSize* s, const QSize& want) override {
        const QSize z = want.isValid() ? want : QSize(32, 32);
        QIcon ic = QIcon::fromTheme(id);
        if (id.startsWith("file:")) {                                                   // the icon a file of this name has
            const auto m = QMimeDatabase().mimeTypeForFile(QUrl::fromPercentEncoding(id.mid(5).toUtf8()), QMimeDatabase::MatchExtension);
            ic = QIcon::fromTheme(m.iconName(), QIcon::fromTheme(m.genericIconName(), QIcon::fromTheme("text-x-generic")));
        }
        QPixmap p = (ic.isNull() ? QIcon::fromTheme("application-x-executable") : ic).pixmap(z);
        if (p.isNull()) { p = QPixmap(z); p.fill(Qt::transparent); }
        if (s) *s = p.size();
        return p;
    }
};
