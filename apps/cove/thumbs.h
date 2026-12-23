#pragma once
#include <QQuickAsyncImageProvider>
#include <QQuickImageProvider>
#include <QThreadPool>
// image://thumb/MTIME/PATH — pictures, videos, PDFs and album covers, through the shared desktop thumbnail cache
class ThumbProvider : public QQuickAsyncImageProvider {
  public:
    ThumbProvider();
    QQuickImageResponse* requestImageResponse(const QString& id, const QSize& size) override;
  private:
    QThreadPool pool;
    int         order = 0;
};
// image://icon/NAME — theme icons
class IconProvider : public QQuickImageProvider {
  public:
    IconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
    QPixmap requestPixmap(const QString& id, QSize* size, const QSize& want) override;
};
