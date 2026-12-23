#include "media.h"
#include "suite.h"
#include <QCollator>
#include <QCryptographicHash>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QLocale>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStringDecoder>
#include <QTimer>
#include <csignal>
#include <functional>
class MprisRoot : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ yes) Q_PROPERTY(bool CanRaise READ yes) Q_PROPERTY(bool HasTrackList READ no) Q_PROPERTY(QString Identity READ id) Q_PROPERTY(QString DesktopEntry READ de) Q_PROPERTY(QStringList SupportedUriSchemes READ sch) Q_PROPERTY(QStringList SupportedMimeTypes READ mt)
  public:
    MprisRoot(PlayerBus* b) : QDBusAbstractAdaptor(b), b(b) {}
    bool yes() const { return true; } bool no() const { return false; } QString id() const { return "Player"; } QString de() const { return "rice.player"; } QStringList sch() const { return {"file"}; } QStringList mt() const { return {"audio/mpeg", "video/mp4"}; }
  public slots:
    void Raise() { Sys().raise("rice.player"); }
    void Quit() { QGuiApplication::quit(); }
  private: PlayerBus* b;
};
class MprisPlayer : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ st) Q_PROPERTY(double Rate READ rate WRITE setRate) Q_PROPERTY(QVariantMap Metadata READ md) Q_PROPERTY(double Volume READ vol WRITE setVol) Q_PROPERTY(qlonglong Position READ pos) Q_PROPERTY(double MinimumRate READ mn) Q_PROPERTY(double MaximumRate READ mxr)
    Q_PROPERTY(bool CanGoNext READ cn) Q_PROPERTY(bool CanGoPrevious READ cp) Q_PROPERTY(bool CanPlay READ has) Q_PROPERTY(bool CanPause READ has) Q_PROPERTY(bool CanSeek READ has) Q_PROPERTY(bool CanControl READ yes)
  public:
    MprisPlayer(PlayerBus* b) : QDBusAbstractAdaptor(b), b(b) {}
    QString st() const { return b->state().value("status", "Stopped").toString(); } double rate() const { return b->state().value("rate", 1.0).toDouble(); } void setRate(double r) { emit b->command("rate", r); } QVariantMap md() const { return b->meta(); } double vol() const { return b->state().value("volume", 1.0).toDouble(); } void setVol(double v) { emit b->command("volume", v); }
    qlonglong pos() const { return qlonglong(b->state()["position"].toDouble() * 1000); } double mn() const { return 0.25; } double mxr() const { return 4; } bool cn() const { return b->state()["canNext"].toBool(); } bool cp() const { return b->state()["canPrev"].toBool(); } bool has() const { return st() != "Stopped"; } bool yes() const { return true; }
  public slots:
    void Next() { emit b->command("next", 0); } void Previous() { emit b->command("prev", 0); } void Pause() { emit b->command("pause", 0); } void PlayPause() { emit b->command("toggle", 0); } void Stop() { emit b->command("stop", 0); } void Play() { emit b->command("play", 0); }
    void Seek(qlonglong us) { emit b->command("seekby", us / 1000.0); } void SetPosition(const QDBusObjectPath&, qlonglong us) { emit b->command("seek", us / 1000.0); } void OpenUri(const QString&) {}
  signals:
    void Seeked(qlonglong Position);
  private: PlayerBus* b;
};
PlayerBus::PlayerBus(QObject* p) : QObject(p) {
    new MprisRoot(this); new MprisPlayer(this);
    auto c = QDBusConnection::sessionBus();
    c.registerObject("/org/mpris/MediaPlayer2", this, QDBusConnection::ExportAdaptors);
    c.registerService("org.mpris.MediaPlayer2.riceplayer");
}
QVariantMap PlayerBus::meta() const {
    QVariantMap m{{"mpris:trackid", QVariant::fromValue(QDBusObjectPath("/rice/track/" + QString::number(m_s["index"].toInt() + 1)))}, {"mpris:length", qlonglong(m_s["length"].toDouble() * 1000)}, {"xesam:title", m_s["title"].toString()}};
    if (!m_s["artist"].toString().isEmpty()) m["xesam:artist"] = QStringList{m_s["artist"].toString()};
    if (!m_s["album"].toString().isEmpty()) m["xesam:album"] = m_s["album"].toString();
    if (!m_s["art"].toString().isEmpty()) m["mpris:artUrl"] = m_s["art"].toString();
    return m;
}
void PlayerBus::setState(const QVariantMap& s) {
    auto a = m_s, b = s; a.remove("position"); b.remove("position");
    m_s = s;
    if (a == b) return;
    auto m = QDBusMessage::createSignal("/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged");
    m << "org.mpris.MediaPlayer2.Player" << QVariantMap{{"PlaybackStatus", s.value("status", "Stopped")}, {"Metadata", meta()}, {"Rate", s.value("rate", 1.0)}, {"Volume", s.value("volume", 1.0)}, {"CanGoNext", s["canNext"].toBool()}, {"CanGoPrevious", s["canPrev"].toBool()}, {"CanPlay", s["status"] != "Stopped"}, {"CanPause", s["status"] != "Stopped"}, {"CanSeek", s["status"] != "Stopped"}} << QStringList();
    QDBusConnection::sessionBus().send(m);
}
void PlayerBus::seeked(double ms) { auto m = QDBusMessage::createSignal("/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Seeked"); m << qlonglong(ms * 1000); QDBusConnection::sessionBus().send(m); }
static bool playable(const QString& p) { static QMimeDatabase db; const QString n = db.mimeTypeForFile(p, QMimeDatabase::MatchExtension).name(); return (n.startsWith("audio/") && !n.contains("mpegurl") && !n.contains("scpls") && !n.contains("midi")) || n.startsWith("video/") || n == "application/ogg" || n == "application/x-matroska" || n == "application/vnd.rn-realmedia"; }
QVariantList PlayerBus::expand(const QStringList& in) const {
    QVariantList r;
    QCollator c; c.setNumericMode(true); c.setCaseSensitivity(Qt::CaseInsensitive);
    const std::function<void(const QString&, int)> add = [&](const QString& p, int d) {
        const QFileInfo i(p);
        if (i.isDir()) { if (d > 6) return; auto l = QDir(p).entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot); std::sort(l.begin(), l.end(), [&](const QFileInfo& a, const QFileInfo& b) { return c.compare(a.fileName(), b.fileName()) < 0; }); for (const auto& x : l) if (x.isDir() || playable(x.filePath())) add(x.filePath(), d + 1); return; }
        if (i.suffix().toLower().startsWith("m3u")) { QFile f(p); if (f.open(QIODevice::ReadOnly)) for (const auto& l : f.readAll().split('\n')) { const QString s = QString::fromUtf8(l).trimmed(); if (!s.isEmpty() && !s.startsWith('#')) { const QString q = QFileInfo(i.dir(), s).absoluteFilePath(); if (QFile::exists(q)) add(q, d + 1); } } return; }
        if (i.exists()) r << QVariantMap{{"path", i.absoluteFilePath()}, {"name", i.completeBaseName()}};
    };
    for (const auto& p : in) add(p.startsWith("file:") ? QUrl(p).toLocalFile() : p, 0);
    return r;
}
QStringList PlayerBus::subtitleFiles(const QString& m) const { const QFileInfo i(m); QStringList r; for (const auto& f : i.dir().entryInfoList({"*.srt", "*.vtt"}, QDir::Files)) if (f.completeBaseName().startsWith(i.completeBaseName(), Qt::CaseInsensitive)) r << f.filePath(); return r; }
QVariantList PlayerBus::subtitles(const QString& p) const {
    QFile f(p); QVariantList r;
    if (!f.open(QIODevice::ReadOnly) || f.size() > 20'000'000) return r;
    const QByteArray b = f.readAll(); QStringDecoder d(QStringDecoder::Utf8); QString s = d(b); if (d.hasError()) s = QString::fromLatin1(b);
    s.replace("\r\n", "\n").replace('\r', '\n');
    static const QRegularExpression t("(?:(\\d+):)?(\\d+):(\\d+)[,.](\\d+)\\s*-->\\s*(?:(\\d+):)?(\\d+):(\\d+)[,.](\\d+)"), tag("\\{\\\\[^}]*\\}|<(?!/?[biu]>)[^>]*>");
    for (const auto& bl : s.split(QRegularExpression("\n[ \t]*\n+"))) { const auto m = t.match(bl); if (!m.hasMatch()) continue; const auto ms = [&](int i) { return m.captured(i).toDouble() * 3600000 + m.captured(i + 1).toDouble() * 60000 + m.captured(i + 2).toDouble() * 1000 + m.captured(i + 3).toDouble(); }; const int nl = bl.indexOf('\n', m.capturedEnd()); if (nl < 0) continue; r << QVariantMap{{"a", ms(1)}, {"b", ms(5)}, {"t", bl.mid(nl + 1).remove(tag).trimmed().replace("\n", "<br>")}}; }
    return r;
}
void PlayerBus::awake(bool on, const QString& why) {
    QDBusInterface i("org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver");
    if (on && !m_cookie) { QDBusReply<uint> r = i.call("Inhibit", "Player", why); if (r.isValid()) m_cookie = r.value(); }
    else if (!on && m_cookie) { i.call("UnInhibit", m_cookie); m_cookie = 0; }
}
QString PlayerBus::cover(const QVariant& v, const QString& key) const { const QImage i = v.value<QImage>(); if (i.isNull()) return {}; const QString d = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/rice-player"; QDir().mkpath(d); const QString p = d + "/" + QString::fromLatin1(QCryptographicHash::hash(key.toUtf8(), QCryptographicHash::Md5).toHex()) + ".jpg"; if (!QFile::exists(p)) i.scaled(600, 600, Qt::KeepAspectRatio, Qt::SmoothTransformation).save(p, "JPG", 90); return QUrl::fromLocalFile(p).toString(); }
bool PlayerBus::savePlaylist(const QString& f, const QStringList& l) const { return writeAtomic(f, ("#EXTM3U\n" + l.join('\n') + "\n").toUtf8()); }

// ── voice memos ──
Recorder::Recorder(QObject* p) : QObject(p) {}
Recorder::~Recorder() { if (m_rec) { m_in->disconnect(this); m_in->terminate(); m_in->waitForFinished(500); m_out->closeWriteChannel(); m_out->waitForFinished(3000); } }
QString Recorder::dir() const { return qEnvironmentVariable("RICE_MEMOS", QStandardPaths::writableLocation(QStandardPaths::MusicLocation) + "/Voice Memos"); }
QVariantList Recorder::memos() const { QVariantList r; for (const auto& i : QDir(dir()).entryInfoList({"*.opus", "*.ogg", "*.m4a", "*.mp3", "*.wav", "*.flac"}, QDir::Files, QDir::Time)) if (i.filePath() != m_file || !m_rec) r << QVariantMap{{"path", i.filePath()}, {"name", i.completeBaseName()}, {"time", i.lastModified()}, {"size", double(i.size())}}; return r; }
QString Recorder::start() {
    if (m_rec) return {};
    QDir().mkpath(dir());
    m_file = uniquePath(dir(), "Recording " + QDateTime::currentDateTime().toString("d MMM, HH.mm"), ".opus");
    m_in = new QProcess(this); m_out = new QProcess(this);
    m_n = 0; m_lv.clear(); m_peak = m_k = 0; m_rest.clear(); m_pause = false;
    connect(m_in, &QProcess::readyReadStandardOutput, this, [this] {
        const QByteArray b = m_rest + m_in->readAllStandardOutput(); const int n = b.size() / 2; m_rest = b.mid(n * 2);
        if (m_pause) return;
        m_out->write(b.constData(), n * 2);
        const auto* s = reinterpret_cast<const qint16*>(b.constData());
        for (int i = 0; i < n; i++) { m_peak = qMax(m_peak, qAbs(int(s[i]))); if (++m_k >= 2400) { m_lv << qMin(1.0, m_peak / 20000.0); if (m_lv.size() > 160) m_lv.removeFirst(); m_k = m_peak = 0; } }
        m_n += n; emit level();
    });
    connect(m_in, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) { emit failed("PipeWire’s recorder (pw-record) isn’t installed"); cancel(); } });
    connect(m_in, &QProcess::finished, this, [this] { if (m_rec) { if (m_n == 0) emit failed("No microphone was found"); end(); } });
    m_out->start("ffmpeg", {"-loglevel", "error", "-y", "-f", "s16le", "-ar", "48000", "-ac", "1", "-i", "-", "-c:a", "libopus", "-b:a", "64k", "-application", "voip", m_file});
    QStringList a{"--rate", "48000", "--channels", "1", "--format", "s16", "--latency", "50ms", "--raw"};
    if (const auto t = qEnvironmentVariable("RICE_MIC"); !t.isEmpty()) a << "--target" << t << "-P" << "{ stream.capture.sink=true }";
    m_in->start("pw-record", a << "-");
    m_rec = true; emit changed();
    return m_file;
}
void Recorder::pause(bool on) { m_pause = on; emit changed(); }
void Recorder::stop() { if (m_rec) { ::kill(pid_t(m_in->processId()), SIGINT); QTimer::singleShot(600, this, [this] { if (m_rec) end(); }); } }
void Recorder::end() { m_rec = false; m_in->disconnect(this); m_in->kill(); m_in->deleteLater(); m_out->closeWriteChannel(); auto* o = m_out; const QString f = m_file; if (m_n == 0) { o->waitForFinished(1000); QFile::remove(f); o->deleteLater(); emit changed(); return; } connect(o, &QProcess::finished, this, [this, o, f] { o->deleteLater(); emit changed(); emit finished(f); }); emit changed(); }
void Recorder::cancel() { if (!m_rec) return; m_n = 0; end(); }
QString Recorder::rename(const QString& p, const QString& n0) { const QString n = QString(n0).replace('/', '-').simplified(); const QFileInfo i(p); if (n.isEmpty() || n == i.completeBaseName()) return p; const QString t = uniquePath(i.path(), n, "." + i.suffix()); const bool ok = QFile::rename(p, t); emit changed(); return ok ? t : p; }
void Recorder::waveform(const QString& path) {
    auto* q = new QProcess(this);
    connect(q, &QProcess::finished, this, [this, q, path] { const QByteArray b = q->readAllStandardOutput(); q->deleteLater(); const auto* s = reinterpret_cast<const qint16*>(b.constData()); const qint64 n = b.size() / 2; QVariantList l; const int B = 140; for (int i = 0; i < B && n > B; i++) { int m = 0; for (qint64 k = n * i / B; k < n * (i + 1) / B; k++) m = qMax(m, qAbs(int(s[k]))); l << m / 20000.0; } emit wave(path, l, n / 4000.0); });
    q->start("ffmpeg", {"-loglevel", "error", "-i", path, "-ac", "1", "-ar", "4000", "-f", "s16le", "-"});
}
QString Recorder::trim(const QString& p, double a, double b) { const QFileInfo i(p); const QString t = uniquePath(i.path(), i.completeBaseName().remove(QRegularExpression(" \\(trimmed\\)( \\d+)?$")) + " (trimmed)", "." + i.suffix()); QProcess q; q.start("ffmpeg", {"-loglevel", "error", "-ss", QString::number(a, 'f', 3), "-to", QString::number(b, 'f', 3), "-i", p, "-c:a", i.suffix() == "opus" ? "libopus" : "copy", t}); q.waitForFinished(20000); emit changed(); return QFileInfo(t).size() > 0 ? t : QString(); }
#include "media.moc"
