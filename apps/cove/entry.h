#pragma once
#include <QHash>
#include <QMimeDatabase>
#include <QMutex>
#include <QString>
#include <QStringList>
#include <QVector>
#include <sys/stat.h>

struct Kind { QString mime, comment, icon, kind; };        // kind: folder image video audio pdf text code archive font app doc other
struct Entry {
    QString     name, path, orig;                          // orig: where a trashed file came from
    qint64      size = 0, mtime = 0, btime = 0, atime = 0, extra = 0;
    uint        mode = 0;
    bool        dir = false, link = false, broken = false, hidden = false, writable = true;
    int         count = -1;                                // items in a folder
    Kind        k;
    QStringList tags;
    QString     look;                                      // a folder's own colour and symbol: "blue|🎵"
    bool same(const Entry& o) const {
        return size == o.size && mtime == o.mtime && mode == o.mode && dir == o.dir && link == o.link && tags == o.tags && look == o.look && k.icon == o.k.icon && extra == o.extra;
    }
};

const Kind& kindOf(const QString& path, const QString& name, bool dir, uint mode, bool sniff);
bool        statEntry(const QString& path, Entry& e, bool sniff = true);
QStringList readTags(const QByteArray& path);
QString     readLook(const QByteArray& path);
QString     ext(const QString& name);
