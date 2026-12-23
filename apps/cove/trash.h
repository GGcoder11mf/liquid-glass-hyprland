#pragma once
#include "entry.h"
// freedesktop.org Trash: the home trash plus .Trash-UID on other mounted drives
namespace Trash {
QString        home();
QStringList    roots();
QVector<Entry> list();
QString        info(const QString& trashed);           // its .trashinfo file
QString        origin(const QString& trashed);
}
