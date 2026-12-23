#pragma once
// Calendars are ordinary iCalendar files, one per calendar: ~/.local/share/rice/calendars/*.ics
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
struct CalEvent {
    QString uid, title, place, notes, url, cal, color;
    QDateTime start, end; bool allDay = false;
    QString freq; int interval = 1, count = 0; QDate until; QList<int> byDay;      // simple RRULEs; anything else is kept but shown once
    QString rawRule; QList<QDate> except; QList<int> alarms;                       // minutes before
    QStringList other;                                                             // properties we don't edit, kept as they were
};
class CalStore : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList calendars READ calendars NOTIFY changed)
  public:
    explicit CalStore(QObject* p = nullptr);
    static QString dir();
    QVariantList calendars() const;
    Q_INVOKABLE QVariantList between(const QDate& a, const QDate& b) const;         // occurrences, sorted
    Q_INVOKABLE QVariantList search(const QString& q) const;
    Q_INVOKABLE QString      put(const QVariantMap& e);
    Q_INVOKABLE void         remove(const QString& uid, const QDate& only = {});    // one occurrence, or all of them
    Q_INVOKABLE void         setVisible(const QString& cal, bool on);
    Q_INVOKABLE void         putCalendar(const QString& name, const QString& color, const QString& old = {});
    Q_INVOKABLE bool         removeCalendar(const QString& name);
    Q_INVOKABLE int          import(const QString& file, const QString& cal);
    Q_INVOKABLE bool         exportTo(const QString& cal, const QString& file) const;
    Q_INVOKABLE int          week(const QDate& d) const { return d.weekNumber(); }
    static QVariantList      reminders(const QDateTime& a, const QDateTime& b);
  signals:
    void changed();
  private:
    void load();
    void save(const QString& cal);
    QList<CalEvent> m_ev; QVariantMap m_meta; QFileSystemWatcher m_w; QTimer m_t;
};
