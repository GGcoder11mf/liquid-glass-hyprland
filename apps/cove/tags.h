#pragma once
#include <QHash>
#include <QMutex>
#include <QObject>
#include <QStringList>
// Tags live in the file itself (user.xdg.tags, shared with KDE); this remembers where tagged files are.
class TagIndex : public QObject {
    Q_OBJECT
  public:
    static TagIndex* get();
    QStringList paths(const QString& tag);
    void        set(const QString& path, const QStringList& tags);
    void        moved(const QString& from, const QString& to);
  signals:
    void changed(const QString& path);
  private:
    TagIndex();
    void save();
    QMutex                      m;
    QHash<QString, QStringList> map;
    QString                     file;
};
