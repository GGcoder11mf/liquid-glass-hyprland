#pragma once
// Alarms, timers and calendar reminders. The Clock and Calendar apps only edit files; the ringer (rice-clock --daemon)
// watches those files, sleeps until the next due moment and rings, so nothing depends on a window being open.
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
int ringerMain(int argc, char** argv);
class ClockStore : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList alarms READ alarms NOTIFY changed)       // { id, h, m, label, days:[1…7], on, sound, snooze }
    Q_PROPERTY(QVariantList timers READ timers NOTIFY changed)       // { id, label, length, end | left }
    Q_PROPERTY(QStringList zones READ zones NOTIFY changed)
    Q_PROPERTY(bool ringer READ ringer NOTIFY changed)
  public:
    explicit ClockStore(QObject* p = nullptr);
    QVariantList alarms() const;
    QVariantList timers() const;
    QStringList  zones() const;
    bool         ringer() const;
    Q_INVOKABLE void         putAlarm(const QVariantMap& a);
    Q_INVOKABLE void         delAlarm(const QString& id);
    Q_INVOKABLE void         putTimer(const QVariantMap& t);
    Q_INVOKABLE void         delTimer(const QString& id);
    Q_INVOKABLE void         setZones(const QStringList& z);
    Q_INVOKABLE QVariantList findZones(const QString& q) const;
    Q_INVOKABLE QVariantMap  zone(const QString& id, const QDateTime& now) const;   // city, h, m, s, offset, day
    Q_INVOKABLE QString      nextAlarm(const QVariantMap& a) const;                  // "in 7 h 20 min"
    Q_INVOKABLE QStringList  sounds() const;
    Q_INVOKABLE void         playSound(const QString& name, bool loop = false);
    Q_INVOKABLE void         stopSound();
    Q_INVOKABLE void         ensureRinger();
    Q_INVOKABLE void         answer(const QString& id, const QString& what);          // from the ringing window: stop | snooze
  signals:
    void changed();
  private:
    void load();
    void save();
    QVariantMap m_d;
    QFileSystemWatcher m_w;
    QTimer m_t;
};
