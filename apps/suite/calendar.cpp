#include "calendar.h"
#include "suite.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QStandardPaths>
#include <QTimeZone>
#include <QUuid>
QString CalStore::dir() { return qEnvironmentVariableIsSet("MACOS_STATE") ? stateDir() + "/calendars" : QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/rice/calendars"; }
static const char* DAYS[] = {"", "MO", "TU", "WE", "TH", "FR", "SA", "SU"};
static QString esc(QString s) { return s.replace("\\", "\\\\").replace("\n", "\\n").replace(",", "\\,").replace(";", "\\;"); }
static QString unesc(const QString& s) { QString o; for (int i = 0; i < s.size(); i++) if (s[i] == '\\' && i + 1 < s.size()) { i++; o += s[i] == 'n' || s[i] == 'N' ? QChar('\n') : s[i]; } else o += s[i]; return o; }
static QDateTime when(const QString& params, const QString& v, bool* day) {
    if (v.size() == 8) { *day = true; return QDate::fromString(v, "yyyyMMdd").startOfDay(); }
    QDateTime t = QDateTime::fromString(v.left(15), "yyyyMMdd'T'HHmmss");
    if (v.endsWith('Z')) t = QDateTime(t.date(), t.time(), QTimeZone::utc());
    else if (const int i = params.indexOf("TZID="); i >= 0) { const QTimeZone z(params.mid(i + 5).section(';', 0, 0).remove('"').toLatin1()); if (z.isValid()) t = QDateTime(t.date(), t.time(), z); }
    return t.toLocalTime();
}
static QList<CalEvent> parse(const QByteArray& data, const QString& cal) {
    QString s = QString::fromUtf8(data);
    s.replace("\r\n", "\n").remove("\n ").remove("\n\t");                       // unfold
    QList<CalEvent> out; CalEvent e; bool in = false; int nest = 0; QStringList sub; qint64 dur = -1;
    for (const auto& l : s.split('\n')) {
        if (l == "BEGIN:VEVENT") { e = {}; e.cal = cal; in = true; nest = 0; dur = -1; continue; }
        if (!in) continue;
        if (l == "END:VEVENT") {
            in = false;
            if (!e.start.isValid()) continue;
            if (!e.end.isValid()) e.end = dur >= 0 ? e.start.addSecs(dur) : e.allDay ? e.start.addDays(1) : e.start;
            if (e.uid.isEmpty()) e.uid = QUuid::createUuid().toString(QUuid::WithoutBraces);
            out << e; continue;
        }
        if (l.startsWith("BEGIN:")) { nest++; sub = {l}; continue; }
        if (nest) {
            sub << l;
            if (l.startsWith("END:")) {
                nest--;
                bool ok = false;
                for (const auto& x : sub) if (x.startsWith("TRIGGER") && !x.contains("DATE-TIME") && !x.contains("RELATED=END")) {
                    const QString t = x.section(':', 1); qint64 n = 0, m = 0;
                    for (const QChar c : t) { if (c.isDigit()) n = n * 10 + c.digitValue(); else { if (c == 'W') m += n * 10080; if (c == 'D') m += n * 1440; if (c == 'H') m += n * 60; if (c == 'M') m += n; n = 0; } }
                    if (t.startsWith('-') || m == 0) { e.alarms << int(m); ok = true; }
                }
                if (!ok) e.other += sub;
            }
            continue;
        }
        int c = -1; bool q = false;
        for (int i = 0; i < l.size(); i++) { if (l[i] == '"') q = !q; if (l[i] == ':' && !q) { c = i; break; } }
        if (c < 0) continue;
        const QString key = l.left(c), v = l.mid(c + 1), k = key.section(';', 0, 0).toUpper(), pr = key.section(';', 1);
        bool day = false;
        if (k == "UID") e.uid = v;
        else if (k == "SUMMARY") e.title = unesc(v);
        else if (k == "LOCATION") e.place = unesc(v);
        else if (k == "DESCRIPTION") e.notes = unesc(v);
        else if (k == "URL") e.url = v;
        else if (k == "DTSTART") { e.start = when(pr, v, &day); e.allDay = day; }
        else if (k == "DTEND") e.end = when(pr, v, &day);
        else if (k == "DURATION") { dur = 0; qint64 n = 0; for (const QChar ch : v) { if (ch.isDigit()) n = n * 10 + ch.digitValue(); else { dur += n * (ch == 'W' ? 604800 : ch == 'D' ? 86400 : ch == 'H' ? 3600 : ch == 'M' ? 60 : ch == 'S' ? 1 : 0); n = 0; } } }
        else if (k == "EXDATE") { for (const auto& x : v.split(',')) e.except << when(pr, x, &day).date(); }
        else if (k == "RRULE") {
            bool simple = true; CalEvent t = e;
            for (const auto& p : v.split(';', Qt::SkipEmptyParts)) {
                const QString a = p.section('=', 0, 0), b = p.section('=', 1);
                if (a == "FREQ") { t.freq = b.toLower(); if (!QStringList{"daily", "weekly", "monthly", "yearly"}.contains(t.freq)) simple = false; }
                else if (a == "INTERVAL") t.interval = qMax(1, b.toInt());
                else if (a == "COUNT") t.count = b.toInt();
                else if (a == "UNTIL") { bool d2 = false; t.until = when({}, b, &d2).date(); }
                else if (a == "BYDAY" && v.contains("WEEKLY")) { for (const auto& d : b.split(',')) for (int i = 1; i <= 7; i++) if (d == DAYS[i]) t.byDay << i; }
                else if (a == "WKST") {}
                else simple = false;
            }
            e.rawRule = v;
            if (simple) { e.freq = t.freq; e.interval = t.interval; e.count = t.count; e.until = t.until; e.byDay = t.byDay; }
        } else if (k != "DTSTAMP" && k != "LAST-MODIFIED") e.other << l;
    }
    return out;
}
static QByteArray fold(const QString& l) { QByteArray b = l.toUtf8(), o; int n = 0; for (int i = 0; i < b.size(); i++) { if (n >= 73 && (uchar(b[i]) & 0xC0) != 0x80) { o += "\r\n "; n = 1; } o += b[i]; n++; } return o + "\r\n"; }
static QByteArray write(const QList<CalEvent>& l, const QString& cal, const QString& color) {
    QByteArray o = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//macOS rice//Calendar//EN\r\n";
    o += fold("X-WR-CALNAME:" + esc(cal)); if (!color.isEmpty()) o += fold("X-APPLE-CALENDAR-COLOR:" + color);
    const QString tz = QString::fromLatin1(QTimeZone::systemTimeZoneId()), stamp = QDateTime::currentDateTimeUtc().toString("yyyyMMdd'T'HHmmss'Z'");
    for (const auto& e : l) {
        if (e.cal != cal) continue;
        o += "BEGIN:VEVENT\r\n"; o += fold("UID:" + e.uid); o += fold("DTSTAMP:" + stamp); o += fold("SUMMARY:" + esc(e.title));
        const auto dt = [&](const char* k, const QDateTime& t) { return fold(e.allDay ? QString("%1;VALUE=DATE:%2").arg(k, t.date().toString("yyyyMMdd")) : e.freq.isEmpty() && e.rawRule.isEmpty() ? QString("%1:%2").arg(k, t.toUTC().toString("yyyyMMdd'T'HHmmss'Z'")) : QString("%1;TZID=%2:%3").arg(k, tz, t.toString("yyyyMMdd'T'HHmmss"))); };
        o += dt("DTSTART", e.start); o += dt("DTEND", e.end);
        if (!e.freq.isEmpty()) {
            QString r = "RRULE:FREQ=" + e.freq.toUpper();
            if (e.interval > 1) r += ";INTERVAL=" + QString::number(e.interval);
            if (e.count) r += ";COUNT=" + QString::number(e.count);
            if (e.until.isValid()) r += ";UNTIL=" + (e.allDay ? e.until.toString("yyyyMMdd") : QDateTime(e.until, QTime(23, 59, 59)).toUTC().toString("yyyyMMdd'T'HHmmss'Z'"));
            if (!e.byDay.isEmpty()) { QStringList d; for (int i : e.byDay) d << DAYS[i]; r += ";BYDAY=" + d.join(','); }
            o += fold(r);
        } else if (!e.rawRule.isEmpty()) o += fold("RRULE:" + e.rawRule);
        for (const auto& x : e.except) o += fold(e.allDay ? "EXDATE;VALUE=DATE:" + x.toString("yyyyMMdd") : "EXDATE;TZID=" + tz + ":" + QDateTime(x, e.start.time()).toString("yyyyMMdd'T'HHmmss"));
        if (!e.place.isEmpty()) o += fold("LOCATION:" + esc(e.place));
        if (!e.notes.isEmpty()) o += fold("DESCRIPTION:" + esc(e.notes));
        if (!e.url.isEmpty()) o += fold("URL:" + e.url);
        for (const auto& x : e.other) o += fold(x);
        for (int m : e.alarms) o += "BEGIN:VALARM\r\nACTION:DISPLAY\r\n" + fold("DESCRIPTION:" + esc(e.title)) + "TRIGGER:-PT" + QByteArray::number(m) + "M\r\nEND:VALARM\r\n";
        o += "END:VEVENT\r\n";
    }
    return o + "END:VCALENDAR\r\n";
}
// calls f(start, end) for every occurrence that touches [a, b)
template <class F> static void expand(const CalEvent& e, const QDateTime& a, const QDateTime& b, F f) {
    const qint64 len = e.start.secsTo(e.end), days = e.start.date().daysTo(e.end.date());
    const auto one = [&](const QDate& d) {
        if (e.except.contains(d)) return;
        const QDateTime s = e.allDay ? d.startOfDay() : QDateTime(d, e.start.time());
        const QDateTime n = e.allDay ? d.addDays(qMax<qint64>(1, days)).startOfDay() : s.addSecs(len);
        if (s < b && (n > a || (s == n && s >= a))) f(s, n);
    };
    if (e.freq.isEmpty()) return one(e.start.date());
    const QDate d0 = e.start.date(), last = b.date();
    int n = 0;
    const auto stop = [&](const QDate& d) { return d > last || (e.until.isValid() && d > e.until) || (e.count && n >= e.count); };
    if (e.freq == "daily") { qint64 k = 0; if (!e.count && d0 < a.date()) k = qMax<qint64>(0, (d0.daysTo(a.date()) - days) / e.interval - 1); for (;; k++) { const QDate d = d0.addDays(k * e.interval); if (stop(d)) break; n++; one(d); } }
    else if (e.freq == "weekly") {
        const auto by = e.byDay.isEmpty() ? QList<int>{d0.dayOfWeek()} : e.byDay;
        const QDate w0 = d0.addDays(1 - d0.dayOfWeek());
        qint64 k = 0; if (!e.count && d0 < a.date()) k = qMax<qint64>(0, (w0.daysTo(a.date()) - days) / 7 / e.interval - 1);
        for (;; k++) { const QDate w = w0.addDays(k * 7 * e.interval); if (w > last || (e.until.isValid() && w > e.until)) return; for (int i = 1; i <= 7; i++) { if (!by.contains(i)) continue; const QDate d = w.addDays(i - 1); if (d < d0) continue; if (stop(d)) return; n++; one(d); } }
    } else for (int k = 0; k < 5000; k++) { const QDate d = e.freq == "monthly" ? d0.addMonths(k * e.interval) : d0.addYears(k * e.interval); if (d.day() != d0.day()) { if (d > last) break; continue; } if (stop(d)) break; n++; one(d); }   // no 31st → skipped, as in iCalendar
}
static QVariantMap map(const CalEvent& e, const QDateTime& s, const QDateTime& n) {
    QVariantList by, al; for (int i : e.byDay) by << i; for (int i : e.alarms) al << i;
    return {{"uid", e.uid}, {"title", e.title}, {"place", e.place}, {"notes", e.notes}, {"url", e.url}, {"cal", e.cal}, {"start", s}, {"end", n}, {"allDay", e.allDay}, {"freq", e.freq}, {"interval", e.interval}, {"count", e.count}, {"until", e.until.isValid() ? e.until.toString(Qt::ISODate) : QString()}, {"byDay", by}, {"alarms", al}, {"first", e.start}, {"repeats", !e.freq.isEmpty() || !e.rawRule.isEmpty()}};
}

CalStore::CalStore(QObject* p) : QObject(p) {
    QDir().mkpath(dir());
    QFile f(dir() + "/calendars.json");
    if (f.open(QIODevice::ReadOnly)) m_meta = QJsonDocument::fromJson(f.readAll()).object().toVariantMap();
    if (QDir(dir()).entryList({"*.ics"}).isEmpty()) { putCalendar("Home", "#0a84ff"); putCalendar("Work", "#ff9f0a"); }
    m_t.setSingleShot(true); m_t.setInterval(80);
    connect(&m_t, &QTimer::timeout, this, &CalStore::load);
    m_w.addPath(dir());
    connect(&m_w, &QFileSystemWatcher::directoryChanged, &m_t, qOverload<>(&QTimer::start));
    load();
}
void CalStore::load() {
    m_ev.clear();
    for (const auto& i : QDir(dir()).entryInfoList({"*.ics"}, QDir::Files)) { QFile f(i.filePath()); if (f.open(QIODevice::ReadOnly)) m_ev += parse(f.readAll(), i.completeBaseName()); }
    emit changed();
}
void CalStore::save(const QString& c) { writeAtomic(dir() + "/" + c + ".ics", write(m_ev, c, m_meta[c].toMap()["color"].toString())); }
QVariantList CalStore::calendars() const {
    QVariantList r;
    for (const auto& i : QDir(dir()).entryInfoList({"*.ics"}, QDir::Files, QDir::Name)) { const auto m = m_meta[i.completeBaseName()].toMap(); r << QVariantMap{{"name", i.completeBaseName()}, {"color", m.value("color", "#30d158")}, {"on", m.value("on", true)}}; }
    return r;
}
QVariantList CalStore::between(const QDate& a, const QDate& b) const {
    QVariantList r;
    for (const auto& e : m_ev) {
        const auto m = m_meta[e.cal].toMap();
        if (!m.value("on", true).toBool()) continue;
        expand(e, a.startOfDay(), b.addDays(1).startOfDay(), [&](const QDateTime& s, const QDateTime& n) { auto x = map(e, s, n); x["color"] = m.value("color", "#30d158"); r << x; });
    }
    std::stable_sort(r.begin(), r.end(), [](const QVariant& x, const QVariant& y) { const auto p = x.toMap(), q = y.toMap(); if (p["allDay"] != q["allDay"]) return p["allDay"].toBool(); return p["start"].toDateTime() < q["start"].toDateTime(); });
    return r;
}
QVariantList CalStore::search(const QString& q) const {
    QVariantList r;
    for (const auto& e : m_ev) if (e.title.contains(q, Qt::CaseInsensitive) || e.place.contains(q, Qt::CaseInsensitive) || e.notes.contains(q, Qt::CaseInsensitive)) { auto x = map(e, e.start, e.end); x["color"] = m_meta[e.cal].toMap().value("color", "#30d158"); r << x; }
    std::stable_sort(r.begin(), r.end(), [](const QVariant& x, const QVariant& y) { return x.toMap()["start"].toDateTime() > y.toMap()["start"].toDateTime(); });
    return r;
}
QString CalStore::put(const QVariantMap& m) {
    CalEvent e; int at = -1;
    for (int i = 0; i < m_ev.size(); i++) if (m_ev[i].uid == m["uid"].toString()) { e = m_ev[i]; at = i; }
    const QString was = at >= 0 ? e.cal : QString();
    if (at < 0) e.uid = QUuid::createUuid().toString(QUuid::WithoutBraces);
    e.title = m["title"].toString(); e.place = m["place"].toString(); e.notes = m["notes"].toString(); e.url = m["url"].toString(); e.cal = m["cal"].toString();
    e.start = m["start"].toDateTime().toLocalTime(); e.end = m["end"].toDateTime().toLocalTime(); e.allDay = m["allDay"].toBool();
    if (e.end < e.start) e.end = e.start;
    if (m.contains("freq")) { const QString f = m["freq"].toString(); if (!f.isEmpty() || !e.freq.isEmpty()) e.rawRule.clear(); e.freq = f; e.interval = qMax(1, m["interval"].toInt()); e.count = m["count"].toInt(); e.until = QDate::fromString(m["until"].toString(), Qt::ISODate); e.byDay.clear(); for (const auto& v : m["byDay"].toList()) e.byDay << v.toInt(); }
    e.alarms.clear(); for (const auto& v : m["alarms"].toList()) e.alarms << v.toInt();
    if (at >= 0) m_ev[at] = e; else m_ev << e;
    save(e.cal);
    if (!was.isEmpty() && was != e.cal) save(was);
    emit changed();
    return e.uid;
}
void CalStore::remove(const QString& uid, const QDate& only) {
    for (int i = 0; i < m_ev.size(); i++) if (m_ev[i].uid == uid) { const QString c = m_ev[i].cal; if (only.isValid()) m_ev[i].except << only; else m_ev.removeAt(i); save(c); emit changed(); return; }
}
void CalStore::setVisible(const QString& c, bool on) { auto m = m_meta[c].toMap(); m["on"] = on; m_meta[c] = m; writeAtomic(dir() + "/calendars.json", QJsonDocument(QJsonObject::fromVariantMap(m_meta)).toJson()); emit changed(); }
void CalStore::putCalendar(const QString& n0, const QString& color, const QString& old) {
    QString n = QString(n0).replace('/', '-').simplified();
    if (n.isEmpty()) return;
    if (!old.isEmpty() && old != n) { if (QFile::exists(dir() + "/" + n + ".ics")) return; for (auto& e : m_ev) if (e.cal == old) e.cal = n; m_meta[n] = m_meta.take(old); }
    auto m = m_meta[n].toMap(); m["color"] = color; if (!m.contains("on")) m["on"] = true; m_meta[n] = m;
    save(n);
    if (!old.isEmpty() && old != n) QFile::remove(dir() + "/" + old + ".ics");
    writeAtomic(dir() + "/calendars.json", QJsonDocument(QJsonObject::fromVariantMap(m_meta)).toJson());
    emit changed();
}
bool CalStore::removeCalendar(const QString& n) { const bool ok = QFile::moveToTrash(dir() + "/" + n + ".ics"); if (ok) { m_ev.removeIf([&](const CalEvent& e) { return e.cal == n; }); m_meta.remove(n); } emit changed(); return ok; }
int CalStore::import(const QString& file, const QString& cal) {
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly)) return -1;
    const auto l = parse(f.readAll(), cal);
    for (const auto& e : l) { bool hit = false; for (auto& x : m_ev) if (x.uid == e.uid && x.cal == cal) { x = e; hit = true; } if (!hit) m_ev << e; }
    save(cal); emit changed();
    return l.size();
}
bool CalStore::exportTo(const QString& c, const QString& to) const { return writeAtomic(to, write(m_ev, c, m_meta[c].toMap()["color"].toString())); }
QVariantList CalStore::reminders(const QDateTime& a, const QDateTime& b) {
    QVariantList r;
    for (const auto& i : QDir(dir()).entryInfoList({"*.ics"}, QDir::Files)) {
        QFile f(i.filePath());
        if (!f.open(QIODevice::ReadOnly)) continue;
        for (const auto& e : parse(f.readAll(), i.completeBaseName())) for (int m : e.alarms)
            expand(e, a, b.addSecs(m * 60 + 86400), [&](const QDateTime& s, const QDateTime&) {
                const QDateTime t = (e.allDay ? s.addSecs(9 * 3600) : s).addSecs(-m * 60);          // all-day reminders at 9 in the morning
                if (t < a || t > b) return;
                const QString w = e.allDay ? (s.date() == t.date() ? "Today" : QLocale().toString(s.date(), "dddd d MMMM")) : (s.date() == t.date() ? "Today" : "Tomorrow") + QString(" at ") + QLocale().toString(s.time(), QLocale::ShortFormat);
                r << QVariantMap{{"uid", e.uid}, {"title", e.title.isEmpty() ? "Event" : e.title}, {"at", t}, {"when", w + (e.place.isEmpty() ? "" : " · " + e.place)}};
            });
    }
    return r;
}
