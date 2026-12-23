#include "trash.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <unistd.h>
QString Trash::home() { return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/Trash"; }
QStringList Trash::roots() {
    QStringList r{home()};
    const QString id = QString::number(getuid());
    for (const auto& v : QStorageInfo::mountedVolumes()) {
        if (!v.isValid() || v.isReadOnly() || v.device().isEmpty() || !v.device().startsWith("/dev/")) continue;
        for (const QString& p : {v.rootPath() + "/.Trash-" + id, v.rootPath() + "/.Trash/" + id}) if (QDir(p + "/files").exists() && !r.contains(p)) r << QDir::cleanPath(p);
    }
    return r;
}
QString Trash::info(const QString& t) {
    const int i = t.lastIndexOf("/files/");
    return i < 0 ? QString() : t.left(i) + "/info/" + t.mid(i + 7).section('/', 0, 0) + ".trashinfo";
}
QString Trash::origin(const QString& t) {
    QFile f(info(t));
    if (!f.open(QIODevice::ReadOnly)) return {};
    while (!f.atEnd()) {
        const QByteArray l = f.readLine().trimmed();
        if (!l.startsWith("Path=")) continue;
        QString p = QUrl::fromPercentEncoding(l.mid(5));
        if (!p.startsWith('/')) {                                                   // relative to the drive's top folder
            QString top = t.left(t.lastIndexOf("/files/"));
            top = top.section('/', 0, top.contains("/.Trash/") ? -3 : -2);
            p = top + "/" + p;
        }
        return QDir::cleanPath(p);
    }
    return {};
}
QVector<Entry> Trash::list() {
    QVector<Entry> out;
    for (const auto& r : roots()) {
        QDir d(r + "/files");
        for (const auto& n : d.entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot)) {
            Entry e;
            if (!statEntry(d.filePath(n), e)) continue;
            e.orig = origin(e.path);
            if (!e.orig.isEmpty()) e.name = e.orig.section('/', -1);
            e.hidden = false;
            QFile f(info(e.path));
            if (f.open(QIODevice::ReadOnly)) for (const auto& l : f.readAll().split('\n')) if (l.startsWith("DeletionDate=")) e.extra = e.mtime = QDateTime::fromString(QString::fromLatin1(l.mid(13).trimmed()), Qt::ISODate).toSecsSinceEpoch();
            out << e;
        }
    }
    return out;
}
