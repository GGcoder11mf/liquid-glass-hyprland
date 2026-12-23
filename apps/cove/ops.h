#pragma once
#include <QMutex>
#include <QObject>
#include <QVariantList>
#include <QVector>
#include <QWaitCondition>
#include <QtQml/qqmlregistration.h>
#include <atomic>

// One undoable step. The inverse of every step is another step, so undo and redo share the same code.
struct Step { enum T { Move, Trash, Restore } t; QString from, to; };
struct Record { QString label; QVector<Step> steps; };

class Job : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("made by Ops")
    Q_PROPERTY(QString title MEMBER title CONSTANT)
    Q_PROPERTY(QString icon MEMBER icon CONSTANT)
    Q_PROPERTY(QString detail READ detail NOTIFY tick)
    Q_PROPERTY(QString state READ state NOTIFY tick)              // running paused conflict done failed cancelled
    Q_PROPERTY(double done READ doneBytes NOTIFY tick)
    Q_PROPERTY(double total READ totalBytes NOTIFY tick)
    Q_PROPERTY(double speed READ speed NOTIFY tick)
    Q_PROPERTY(double eta READ eta NOTIFY tick)
    Q_PROPERTY(QStringList errors READ errors NOTIFY tick)
    Q_PROPERTY(QVariantMap conflict READ conflict NOTIFY conflictChanged)
  public:
    QString title, icon;
    Q_INVOKABLE void pause();
    Q_INVOKABLE void resume();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void resolve(const QString& action, bool all);     // replace skip both merge cancel
    QString     detail() const { QMutexLocker l(&m); return m_detail; }
    QString     state() const { QMutexLocker l(&m); return m_state; }
    double      doneBytes() const { return bytes; }
    double      totalBytes() const { return total; }
    double      speed() const { return m_speed; }
    double      eta() const { return m_speed > 0 ? (total - bytes) / m_speed : -1; }
    QStringList errors() const { QMutexLocker l(&m); return m_errors; }
    QVariantMap conflict() const { QMutexLocker l(&m); return m_conflict; }
  signals:
    void tick();
    void conflictChanged();
    void finished(bool ok, const QStringList& results);

  private:
    friend class Ops;
    bool    checkpoint();                                           // blocks while paused; false = cancelled
    QString ask(const QString& src, const QString& dst, bool dirs);
    void    set(const QString& state) { { QMutexLocker l(&m); m_state = state; } emit tick(); }
    void    say(const QString& d) { QMutexLocker l(&m); m_detail = d; }
    void    fail(const QString& e) { QMutexLocker l(&m); m_errors << e; }
    void    sample();

    mutable QMutex m;
    QWaitCondition cond;
    std::atomic<qint64> bytes{0}, total{0};
    std::atomic<bool>   stop{false}, hold{false};
    qint64  m_last = 0, m_lastT = 0;
    double  m_speed = 0;
    QString m_detail, m_state = "running", m_answer, m_forFiles, m_forDirs;
    QStringList m_errors, results;
    QVariantMap m_conflict;
    Record      rec;
};

class Ops : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QVariantList jobs READ jobs NOTIFY jobsChanged)
    Q_PROPERTY(QString undoText READ undoText NOTIFY historyChanged)
    Q_PROPERTY(QString redoText READ redoText NOTIFY historyChanged)
    Q_PROPERTY(bool canPaste READ canPaste NOTIFY clipboardChanged)
    Q_PROPERTY(QStringList cutPaths READ cutPaths NOTIFY clipboardChanged)
  public:
    explicit Ops(QObject* p = nullptr);
    QVariantList jobs() const;
    QString      undoText() const { return m_undo.isEmpty() ? QString() : m_undo.last().label; }
    QString      redoText() const { return m_redo.isEmpty() ? QString() : m_redo.last().label; }
    bool         canPaste() const;
    QStringList  cutPaths() const { return m_cut; }

    Q_INVOKABLE Job* copy(const QStringList& src, const QString& dir);
    Q_INVOKABLE Job* move(const QStringList& src, const QString& dir);
    Q_INVOKABLE Job* duplicate(const QStringList& src);
    Q_INVOKABLE Job* trash(const QStringList& src);
    Q_INVOKABLE Job* erase(const QStringList& src);                 // permanent, not undoable
    Q_INVOKABLE Job* restore(const QStringList& trashed);
    Q_INVOKABLE Job* emptyTrash();
    Q_INVOKABLE Job* compress(const QStringList& src, const QString& name, const QString& format, const QString& password = {});
    Q_INVOKABLE Job* extract(const QString& archive, const QString& dir, const QString& password = {});
    Q_INVOKABLE QString rename(const QString& path, const QString& name);              // returns an error or ""
    Q_INVOKABLE QString renameMany(const QStringList& paths, const QStringList& names);
    Q_INVOKABLE QString makeFolder(const QString& dir, const QString& name, const QStringList& moveInto = {});   // returns the path, or "!error"
    Q_INVOKABLE QString makeFile(const QString& dir, const QString& name, const QString& templ = {});
    Q_INVOKABLE void    makeLink(const QStringList& src, const QString& dir);
    Q_INVOKABLE void    undo();
    Q_INVOKABLE void    redo();
    Q_INVOKABLE void    clip(const QStringList& paths, bool cut);
    Q_INVOKABLE Job*    paste(const QString& dir);
    Q_INVOKABLE void    dismiss(Job* j);
    Q_INVOKABLE bool    sameDrive(const QString& a, const QString& b) const;
  signals:
    void jobsChanged();
    void historyChanged();
    void clipboardChanged();
    void created(const QStringList& paths);                          // select these when they appear
    void failed(const QString& message);

  private:
    template <class F> Job* start(const QString& title, const QString& icon, F&& work);
    void push(const Record& r);
    static Record  play(const Record& r, QStringList* errs);         // performs steps, returns the inverse
    static QString toTrash(const QString& path, QString* err);
    static QString fromTrash(const QString& trashed, const QString& orig, QString* err);
    static bool    copyTree(Job*, const QString& src, const QString& dst);
    static bool    copyFile(Job*, const QByteArray& src, const QByteArray& dst, const struct stat&);
    static void    transfer(Job*, const QString& src, const QString& dir, bool move);
    static void    removeTree(Job*, const QString& path);
    static int     process(Job*, const QString& prog, const QStringList& args, const QString& dir, QByteArray* err);
    QVector<Job*>  m_jobs;
    QVector<Record> m_undo, m_redo;
    QStringList    m_cut;
};
QString uniqueName(const QString& dir, const QString& name, const QString& word = {});
