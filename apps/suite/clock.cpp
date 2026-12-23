#include "clock.h"
#include "calendar.h"
#include "os.h"
#include "suite.h"
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLocale>
#include <QProcess>
#include <QSocketNotifier>
#include <QTimeZone>
#include <QUuid>
#include <csignal>
#include <sys/prctl.h>
#include <sys/timerfd.h>
#include <unistd.h>

static QString     file() { return stateDir() + "/clock.json"; }
static QString     sock() { return qEnvironmentVariable("XDG_RUNTIME_DIR") + "/rice-ringer" + (qEnvironmentVariableIsSet("MACOS_TEST") ? "-" + QString::number(qHash(stateDir()), 16) : QString()) + ".sock"; }
static QVariantMap readState() { QFile f(file()); return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object().toVariantMap() : QVariantMap(); }
static void        writeState(const QVariantMap& m) { writeAtomic(file(), QJsonDocument(QJsonObject::fromVariantMap(m)).toJson(QJsonDocument::Indented)); }
static QByteArray  tell(const QByteArray& m) { QLocalSocket s; s.connectToServer(sock()); if (!s.waitForConnected(150)) return {}; s.write(m + "\n"); s.waitForBytesWritten(300); s.waitForReadyRead(400); return s.readAll(); }

// reminders of the desktop widget and Spotlight (shell/services/Reminders.qml writes the same file)
static QString remFile() { return QFileInfo(CalStore::dir()).path() + "/reminders.json"; }
static QVariantList readRem() { QFile f(remFile()); return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object()["items"].toArray().toVariantList() : QVariantList(); }
static void changeRem(const QString& id, bool done) {
    auto l = readRem();
    for (auto& v : l) {
        auto r = v.toMap(); if (r["id"] != id) continue;
        const auto now = QDateTime::currentDateTime();
        if (!done) { r["due"] = double(now.addSecs(3600).toMSecsSinceEpoch()); r["allDay"] = false; }
        else r["tick"] = double(now.toMSecsSinceEpoch());            // the shell finishes it: a repeating one moves on to its next day
        v = r;
    }
    writeAtomic(remFile(), QJsonDocument(QJsonObject{{"items", QJsonArray::fromVariantList(l)}}).toJson(QJsonDocument::Indented));
}

// next moment an alarm should ring, strictly after `from`
static QDateTime due(const QVariantMap& a, const QDateTime& from) {
    if (!a["on"].toBool()) return {};
    const QTime t(a["h"].toInt(), a["m"].toInt());
    const auto days = a["days"].toList();
    for (int i = 0; i <= 7; i++) {
        const QDate d = from.date().addDays(i);
        const QDateTime x(d, t);
        if (x <= from) continue;
        if (days.isEmpty()) return x;
        for (const auto& v : days) if (v.toInt() == d.dayOfWeek()) return x;
    }
    return {};
}
static QStringList player(const QString& sound) {
    const QString p = sound.startsWith('/') ? sound : "/usr/share/sounds/freedesktop/stereo/" + (sound.isEmpty() ? QString("alarm-clock-elapsed") : sound) + ".oga";
    return {"pw-play", QFileInfo::exists(p) ? p : QString("/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga")};
}

ClockStore::ClockStore(QObject* p) : QObject(p) {
    m_t.setSingleShot(true); m_t.setInterval(40);
    connect(&m_t, &QTimer::timeout, this, &ClockStore::load);
    connect(&m_w, &QFileSystemWatcher::directoryChanged, &m_t, qOverload<>(&QTimer::start));
    connect(&m_w, &QFileSystemWatcher::fileChanged, &m_t, qOverload<>(&QTimer::start));
    if (!QFile::exists(file())) writeState({{"zones", QStringList{QString::fromLatin1(QTimeZone::systemTimeZoneId()), "Europe/London", "America/New_York", "Asia/Tokyo"}}, {"alarms", QVariantList()}, {"timers", QVariantList()}});
    m_w.addPath(stateDir());
    load();
}
void ClockStore::load() { if (!m_w.files().contains(file())) m_w.addPath(file()); const auto n = readState(); if (n != m_d) { m_d = n; } emit changed(); }
void ClockStore::save() { writeState(m_d); emit changed(); }
QVariantList ClockStore::alarms() const { return m_d["alarms"].toList(); }
QVariantList ClockStore::timers() const { return m_d["timers"].toList(); }
QStringList  ClockStore::zones() const { return m_d["zones"].toStringList(); }
bool         ClockStore::ringer() const { return tell("ping") == "ok\n"; }
static void put(QVariantMap& d, const QString& key, QVariantMap a) {
    auto l = d[key].toList();
    if (a["id"].toString().isEmpty()) a["id"] = QUuid::createUuid().toString(QUuid::Id128).left(12);
    bool done = false;
    for (auto& v : l) if (v.toMap()["id"] == a["id"]) { v = a; done = true; }
    if (!done) l << a;
    if (key == "alarms") std::stable_sort(l.begin(), l.end(), [](const QVariant& x, const QVariant& y) { const auto p = x.toMap(), q = y.toMap(); return p["h"].toInt() * 60 + p["m"].toInt() < q["h"].toInt() * 60 + q["m"].toInt(); });
    d[key] = l;
}
static void del(QVariantMap& d, const QString& key, const QString& id) { auto l = d[key].toList(); l.removeIf([&](const QVariant& v) { return v.toMap()["id"].toString() == id; }); d[key] = l; }
void ClockStore::putAlarm(const QVariantMap& a) { m_d = readState(); QVariantMap b = a; b.remove("snoozed"); put(m_d, "alarms", b); save(); ensureRinger(); }
void ClockStore::delAlarm(const QString& id) { m_d = readState(); del(m_d, "alarms", id); save(); }
void ClockStore::putTimer(const QVariantMap& t) { m_d = readState(); put(m_d, "timers", t); save(); ensureRinger(); }
void ClockStore::delTimer(const QString& id) { m_d = readState(); del(m_d, "timers", id); save(); }
void ClockStore::setZones(const QStringList& z) { m_d = readState(); m_d["zones"] = z; save(); }
static QString city(const QString& id) { return id.section('/', -1).replace('_', ' '); }
QVariantList ClockStore::findZones(const QString& q) const {
    QVariantList r;
    const QString s = q.trimmed();
    for (const auto& b : QTimeZone::availableTimeZoneIds()) {
        const QString id = QString::fromLatin1(b);
        if (!id.contains('/') || id.startsWith("Etc/") || id.startsWith("SystemV") || id.startsWith("US/") || id.startsWith("posix")) continue;
        const QTimeZone z(b);
        const QString land = QLocale::territoryToString(z.territory());
        if (!s.isEmpty() && !city(id).contains(s, Qt::CaseInsensitive) && !land.contains(s, Qt::CaseInsensitive) && !id.contains(s, Qt::CaseInsensitive)) continue;
        r << QVariantMap{{"id", id}, {"city", city(id)}, {"land", land}};
        if (r.size() >= 200) break;
    }
    std::stable_sort(r.begin(), r.end(), [&](const QVariant& a, const QVariant& b) { const auto x = a.toMap()["city"].toString(), y = b.toMap()["city"].toString(); const bool p = x.startsWith(s, Qt::CaseInsensitive), n = y.startsWith(s, Qt::CaseInsensitive); return p != n ? p : x < y; });
    return r;
}
QVariantMap ClockStore::zone(const QString& id, const QDateTime& now) const {
    const QTimeZone z(id.toLatin1());
    const QDateTime t = now.toTimeZone(z);
    const int diff = (z.offsetFromUtc(now) - QTimeZone::systemTimeZone().offsetFromUtc(now)) / 60, days = now.date().daysTo(t.date());
    const QString o = diff == 0 ? "Same time" : QString("%1%2%3").arg(diff > 0 ? "+" : "−").arg(qAbs(diff) / 60).arg(qAbs(diff) % 60 ? QString(":%1").arg(qAbs(diff) % 60, 2, 10, QChar('0')) : QString()) + " h";
    return {{"city", city(id)}, {"h", t.time().hour()}, {"m", t.time().minute()}, {"s", t.time().second()}, {"offset", o}, {"day", days == 0 ? "Today" : days > 0 ? "Tomorrow" : "Yesterday"}, {"abbr", z.abbreviation(now)}};
}
QString ClockStore::nextAlarm(const QVariantMap& a) const {
    const QDateTime n = QDateTime::currentDateTime(), d = due(a, n);
    if (!d.isValid()) return {};
    const int m = int((n.secsTo(d) + 59) / 60);
    return m < 60 ? QString("in %1 min").arg(m) : m < 1440 ? QString("in %1 h%2").arg(m / 60).arg(m % 60 ? QString(" %1 min").arg(m % 60) : QString()) : QString("in %1 d %2 h").arg(m / 1440).arg(m % 1440 / 60);
}
QStringList ClockStore::sounds() const { QStringList r; for (const auto& s : {"alarm-clock-elapsed", "phone-incoming-call", "bell", "complete", "message-new-instant", "window-attention", "service-login"}) if (QFile::exists(QString("/usr/share/sounds/freedesktop/stereo/%1.oga").arg(s))) r << s; return r; }
static QProcess* s_play = nullptr;
void ClockStore::playSound(const QString& n, bool) { stopSound(); s_play = new QProcess(this); auto a = player(n); const QString p = a.takeFirst(); s_play->start(p, a); }
void ClockStore::stopSound() { if (s_play) { s_play->kill(); s_play->deleteLater(); s_play = nullptr; } }
void ClockStore::ensureRinger() { if (!ringer()) { QProcess::startDetached(selfPath(), {"clock", "--daemon"}); QTimer::singleShot(400, this, &ClockStore::changed); } }
void ClockStore::answer(const QString& id, const QString& w) { tell(w.toLatin1() + " " + id.toUtf8()); }

// ───────────────────────── ringer ─────────────────────────
class Ringer : public QObject {
    Q_OBJECT
  public:
    Ringer() {
        // wall-clock timer that also fires when the clock is changed or the PC wakes up
        m_fd = timerfd_create(CLOCK_REALTIME, TFD_NONBLOCK | TFD_CLOEXEC);
        auto* n = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
        connect(n, &QSocketNotifier::activated, this, [this] { quint64 x; (void)!::read(m_fd, &x, 8); check(); });
        m_deb.setSingleShot(true); m_deb.setInterval(50);
        connect(&m_deb, &QTimer::timeout, this, [this] { m_w.addPath(file()); check(); });
        QDir().mkpath(CalStore::dir());
        m_w.addPaths({stateDir(), file(), CalStore::dir(), QFileInfo(remFile()).path()});
        connect(&m_w, &QFileSystemWatcher::directoryChanged, &m_deb, qOverload<>(&QTimer::start));
        connect(&m_w, &QFileSystemWatcher::fileChanged, &m_deb, qOverload<>(&QTimer::start));
        connect(&m_play, &QProcess::finished, this, [this] { if (!m_ring.isEmpty()) QTimer::singleShot(350, this, &Ringer::sound); });
        QLocalServer::removeServer(sock());
        m_srv.setSocketOptions(QLocalServer::UserAccessOption);
        m_srv.listen(sock());
        connect(&m_srv, &QLocalServer::newConnection, this, [this] {
            auto* c = m_srv.nextPendingConnection();
            connect(c, &QLocalSocket::disconnected, c, &QObject::deleteLater);
            connect(c, &QLocalSocket::readyRead, this, [this, c] { const auto l = c->readLine().trimmed(); c->write("ok\n"); c->flush(); if (l == "quit") return qApp->quit(); const int i = l.indexOf(' '); if (i > 0) answer(QString::fromUtf8(l.mid(i + 1)), l.left(i) == "snooze"); });
        });
        QDBusConnection::sessionBus().connect("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "ActionInvoked", this, SLOT(action(uint, QString)));
        const auto s = readState();
        m_last = QDateTime::fromMSecsSinceEpoch(qint64(s["ringerSeen"].toDouble()));
        const auto now = QDateTime::currentDateTime();
        if (!m_last.isValid() || m_last.secsTo(now) > 600 || m_last > now) m_last = now.addSecs(-1);     // don't ring for things missed long ago
        check();
    }
  public slots:
    void action(uint nid, const QString& a) { for (auto it = m_note.begin(); it != m_note.end(); ++it) if (it.value() == nid) { if (it.key().startsWith("rem:")) { if (a == "done" || a == "later") changeRem(it.key().mid(4), a == "done"); m_note.erase(it); return; } answer(it.key(), a == "snooze"); return; } }
  private:
    void arm(const QDateTime& t) {
        itimerspec i{};
        if (t.isValid()) { const qint64 ms = qMax<qint64>(1, t.toMSecsSinceEpoch()); i.it_value.tv_sec = ms / 1000; i.it_value.tv_nsec = (ms % 1000) * 1000000; }
        else i.it_value.tv_sec = QDateTime::currentSecsSinceEpoch() + 86400;
        timerfd_settime(m_fd, TFD_TIMER_ABSTIME | TFD_TIMER_CANCEL_ON_SET, &i, nullptr);
    }
    void check() {
        const QDateTime now = QDateTime::currentDateTime();
        if (now < m_last) m_last = now;                                            // clock was set back
        QVariantMap st = readState();
        QDateTime next;
        const auto soon = [&](const QDateTime& t) { if (t.isValid() && t > now && (!next.isValid() || t < next)) next = t; };
        bool dirty = false;
        auto al = st["alarms"].toList();
        for (auto& v : al) {
            auto a = v.toMap();
            const QDateTime sn = QDateTime::fromMSecsSinceEpoch(qint64(a["snoozed"].toDouble()));
            if (a["snoozed"].toDouble() > 0 && a["on"].toBool()) { if (sn <= now) { a.remove("snoozed"); v = a; dirty = true; ring(a["id"].toString(), a["label"].toString().isEmpty() ? "Alarm" : a["label"].toString(), "Snoozed alarm", a["sound"].toString(), true); if (a["days"].toList().isEmpty()) { a["on"] = false; v = a; } } else soon(sn); }
            const QDateTime d = due(a, m_last);
            if (d.isValid() && d <= now) {
                ring(a["id"].toString(), a["label"].toString().isEmpty() ? "Alarm" : a["label"].toString(), QLocale().toString(d.time(), QLocale::ShortFormat), a["sound"].toString(), a.value("snooze", true).toBool());
                if (a["days"].toList().isEmpty()) { a["on"] = false; v = a; dirty = true; }        // one-off alarms switch themselves off
            }
            soon(due(a, now));
        }
        auto tl = st["timers"].toList();
        for (auto& v : tl) {
            auto t = v.toMap();
            const qint64 e = qint64(t["end"].toDouble());
            if (!e) continue;
            const QDateTime d = QDateTime::fromMSecsSinceEpoch(e);
            if (d <= now) { ring(t["id"].toString(), t["label"].toString().isEmpty() ? "Timer" : t["label"].toString(), "Time’s up", t["sound"].toString(), false); t["end"] = 0; t["left"] = t["length"]; v = t; dirty = true; }
            else soon(d);
        }
        if (dirty) { st["alarms"] = al; st["timers"] = tl; }
        // calendar reminders: a notification and one chime, no ringing
        const auto rem = CalStore::reminders(m_last, now.addDays(2));
        for (const auto& v : rem) {
            const auto r = v.toMap();
            const QDateTime t = r["at"].toDateTime();
            if (t > m_last && t <= now) { notify(r["uid"].toString(), r["title"].toString(), r["when"].toString(), "rice.calendar", {}, false); QProcess::startDetached("pw-play", player("complete").mid(1)); }
            else soon(t);
        }
        for (const auto& v : readRem()) {
            const auto r = v.toMap();
            if (r["done"].toDouble() > 0 || r["due"].toDouble() <= 0) continue;
            QDateTime t = QDateTime::fromMSecsSinceEpoch(qint64(r["due"].toDouble()));
            if (r["allDay"].toBool()) t = t.addSecs(9 * 3600);                    // without an hour: at 9 in the morning
            if (t > m_last && t <= now) { notify("rem:" + r["id"].toString(), r["title"].toString(), "Reminder", "rice.calendar", {"done", "Mark as Done", "later", "In 1 Hour"}, false); QProcess::startDetached("pw-play", player("complete").mid(1)); }
            else soon(t);
        }
        m_last = now;
        st["ringerSeen"] = double(now.toMSecsSinceEpoch());
        if (dirty) writeState(st);
        arm(next);
    }
    void ring(const QString& id, const QString& title, const QString& body, const QString& snd, bool snooze) {
        m_ring[id] = snd;
        notify(id, title, body, "rice.clock", snooze ? QStringList{"stop", "Stop", "snooze", "Snooze"} : QStringList{"stop", "Stop"}, true);
        QProcess::startDetached(selfPath(), {"ring", id, title, body, snooze ? "1" : "0"});
        if (m_play.state() == QProcess::NotRunning) sound();
        QTimer::singleShot(10 * 60 * 1000, this, [this, id] { answer(id, false); });              // give up after ten minutes
    }
    void sound() { if (m_ring.isEmpty() || m_play.state() != QProcess::NotRunning) return; auto a = player(m_ring.first()); const QString p = a.takeFirst(); m_play.start(p, a); }
    void answer(const QString& id, bool snooze) {
        if (!m_ring.contains(id)) return;
        m_ring.remove(id);
        if (m_ring.isEmpty() && m_play.state() != QProcess::NotRunning) m_play.kill();
        if (m_note.contains(id)) { QDBusInterface n("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications"); n.asyncCall("CloseNotification", m_note.take(id)); }
        if (snooze) { auto st = readState(); auto l = st["alarms"].toList(); for (auto& v : l) { auto a = v.toMap(); if (a["id"] == id) { a["snoozed"] = double(QDateTime::currentDateTime().addSecs(9 * 60).toMSecsSinceEpoch()); a["on"] = true; v = a; } } st["alarms"] = l; writeState(st); }
        emit answered(id);
        QFile::remove(stateDir() + "/ringing-" + id);
    }
    void notify(const QString& id, const QString& t, const QString& b, const QString& icon, const QStringList& act, bool urgent) {
        QDBusInterface n("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications");
        QVariantMap h{{"desktop-entry", icon}};
        if (urgent) h["urgency"] = QVariant::fromValue(uchar(2));
        QDBusReply<uint> r = n.call("Notify", icon == "rice.clock" ? "Clock" : id.startsWith("rem:") ? "Reminders" : "Calendar", uint(0), icon, t, b, act, h, urgent ? 0 : -1);
        if (r.isValid() && !act.isEmpty()) m_note[id] = r.value();
    }
    int m_fd; QTimer m_deb; QFileSystemWatcher m_w; QLocalServer m_srv; QProcess m_play; QDateTime m_last;
    QMap<QString, QString> m_ring; QHash<QString, uint> m_note;
  signals:
    void answered(const QString&);
};
int ringerMain(int argc, char** argv) {
    QCoreApplication a(argc, argv);
    QCoreApplication::setApplicationName("rice-clock");
    if (tell("ping") == "ok\n") return 0;                                          // one is enough
    Ringer r;
    return a.exec();
}
#include "clock.moc"
