#pragma once
// Player: playlists, subtitles, MPRIS (media keys, Dynamic Island, Control Center), keeping the screen on.
// Memos: recording through PipeWire and ffmpeg, waveforms.
#include <QDBusObjectPath>
#include <QObject>
#include <QProcess>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
class PlayerBus : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantMap state MEMBER m_s WRITE setState)       // status title artist album art length position volume rate canNext canPrev
  public:
    explicit PlayerBus(QObject* p = nullptr);
    void setState(const QVariantMap&);
    QVariantMap state() const { return m_s; }
    QVariantMap meta() const;
    Q_INVOKABLE QVariantList expand(const QStringList& paths) const;        // files and folders → [{path,name}]
    Q_INVOKABLE QVariantList subtitles(const QString& path) const;          // .srt / .vtt → [{a,b,t}]
    Q_INVOKABLE QStringList  subtitleFiles(const QString& media) const;
    Q_INVOKABLE void         awake(bool on, const QString& why);
    Q_INVOKABLE void         seeked(double ms);
    Q_INVOKABLE QString      cover(const QVariant& image, const QString& key) const;
    Q_INVOKABLE bool         savePlaylist(const QString& file, const QStringList& paths) const;
  signals:
    void command(const QString& what, double value);
  private:
    QVariantMap m_s; uint m_cookie = 0;
};
class Recorder : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString dir READ dir CONSTANT)
    Q_PROPERTY(bool recording MEMBER m_rec NOTIFY changed)
    Q_PROPERTY(bool paused MEMBER m_pause NOTIFY changed)
    Q_PROPERTY(double seconds READ seconds NOTIFY level)
    Q_PROPERTY(QVariantList levels MEMBER m_lv NOTIFY level)
    Q_PROPERTY(QVariantList memos READ memos NOTIFY changed)
  public:
    explicit Recorder(QObject* p = nullptr);
    ~Recorder() override;
    QString      dir() const;
    double       seconds() const { return m_n / 48000.0; }
    QVariantList memos() const;
    Q_INVOKABLE QString      start();
    Q_INVOKABLE void         pause(bool on);
    Q_INVOKABLE void         stop();
    Q_INVOKABLE void         cancel();
    Q_INVOKABLE QString      rename(const QString& path, const QString& name);
    Q_INVOKABLE void         waveform(const QString& path);
    Q_INVOKABLE QString      trim(const QString& path, double a, double b);
  signals:
    void changed();
    void level();
    void wave(const QString& path, const QVariantList& peaks, double seconds);
    void finished(const QString& path);
    void failed(const QString& why);
  private:
    void end();
    QProcess *m_in = nullptr, *m_out = nullptr; bool m_rec = false, m_pause = false; qint64 m_n = 0; QVariantList m_lv; QString m_file; int m_peak = 0, m_k = 0; QByteArray m_rest;
};
