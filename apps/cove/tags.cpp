#include "tags.h"
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <sys/xattr.h>
TagIndex* TagIndex::get() { static TagIndex* t = new TagIndex; return t; }
TagIndex::TagIndex() {
    const QString d = qEnvironmentVariable("MACOS_STATE", QDir::homePath() + "/.local/state/macos");
    QDir().mkpath(d);
    file = d + "/tags.json";
    QFile f(file);
    if (f.open(QIODevice::ReadOnly)) {
        const auto o = QJsonDocument::fromJson(f.readAll()).object();
        for (auto it = o.begin(); it != o.end(); ++it) map[it.key()] = it.value().toVariant().toStringList();
    }
}
void TagIndex::save() {
    QJsonObject o;
    for (auto it = map.begin(); it != map.end(); ++it) o[it.key()] = QJsonArray::fromStringList(it.value());
    QSaveFile f(file);
    if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(o).toJson(QJsonDocument::Compact)); f.commit(); }
}
QStringList TagIndex::paths(const QString& tag) {
    QMutexLocker l(&m);
    QStringList r;
    for (auto it = map.begin(); it != map.end(); ++it) if (it.value().contains(tag)) r << it.key();
    return r;
}
void TagIndex::set(const QString& path, const QStringList& tags) {
    const QByteArray p = QFile::encodeName(path), v = tags.join(',').toUtf8();
    if (tags.isEmpty()) removexattr(p.constData(), "user.xdg.tags");
    else if (setxattr(p.constData(), "user.xdg.tags", v.constData(), v.size(), 0) != 0) return;
    { QMutexLocker l(&m); if (tags.isEmpty()) map.remove(path); else map[path] = tags; save(); }
    emit changed(path);
}
void TagIndex::moved(const QString& from, const QString& to) {
    QMutexLocker l(&m);
    bool any = false;
    for (const auto& k : map.keys())
        if (k == from || k.startsWith(from + "/")) { map[to + k.mid(from.size())] = map.take(k); any = true; }
    if (any) save();
}
