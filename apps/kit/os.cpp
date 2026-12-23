#include "os.h"
#include <QWindow>
#include <QMouseEvent>
#include <QClipboard>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QMimeData>
#include <QProcess>
#include <QQmlEngine>
#include <QSettings>
#include <QRect>
#include <QUrl>
#include <pwd.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

Os* Os::instance() {
    static Os* o = new Os(qApp);
    return o;
}
Os* Os::create(QQmlEngine*, QJSEngine*) {
    Os* o = instance();
    QJSEngine::setObjectOwnership(o, QJSEngine::CppOwnership);
    return o;
}

bool Os::eventFilter(QObject* o, QEvent* e) {
    if (e->type() == QEvent::MouseButtonPress || e->type() == QEvent::MouseMove)
        if (const auto* w = qobject_cast<QWindow*>(o); w && w->type() != Qt::Popup) m_at = static_cast<QMouseEvent*>(e)->position();
    return false;
}
Os::Os(QObject* parent) : QObject(parent) {
    if (qApp) qApp->installEventFilter(this);
    QString dir = qEnvironmentVariable("MACOS_STATE");
    if (dir.isEmpty()) dir = QDir::homePath() + "/.local/state/macos";
    m_file = dir + "/prefs.json";
    m_watch.addPath(dir);
    m_watch.addPath(m_file);
    m_reload.setSingleShot(true);
    m_reload.setInterval(60);
    connect(&m_reload, &QTimer::timeout, this, &Os::load);
    connect(&m_watch, &QFileSystemWatcher::fileChanged, &m_reload, qOverload<>(&QTimer::start));
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, &m_reload, qOverload<>(&QTimer::start));
    load();
}

void Os::load() {
    if (!m_watch.files().contains(m_file)) m_watch.addPath(m_file);       // atomic saves replace the file
    QFile f(m_file);
    if (!f.open(QIODevice::ReadOnly)) return;
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    if (o.isEmpty()) return;
    QVariantMap m;
    for (const char* k : {"dark", "accent", "glassStyle", "reduceTransparency", "reduceMotion", "clock24h", "tiling", "contrast", "weekStart", "fahrenheit", "focusModes"})
        if (o.contains(QLatin1String(k))) m[QLatin1String(k)] = o[QLatin1String(k)].toVariant();
    if (m == m_prefs) return;
    m_prefs = m;
    emit prefsChanged();
}

QString Os::home() const { return QDir::homePath(); }
QString Os::rice() const { const QString r = qEnvironmentVariable("RICE_ROOT"); return r.isEmpty() ? QDir::homePath() + "/.config/hypr/rices/macos" : r; }      // a second copy to try things in
QString Os::user() const {
    const passwd* p = getpwuid(getuid());
    const QString g = p ? QString::fromUtf8(p->pw_gecos).section(',', 0, 0) : QString();
    return g.isEmpty() && p ? QString::fromUtf8(p->pw_name) : g;
}

QByteArray Os::hypr(const QByteArray& cmd) {
    const QByteArray path = qgetenv("XDG_RUNTIME_DIR") + "/hypr/" + qgetenv("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket.sock";
    const int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return {};
    sockaddr_un a{};
    a.sun_family = AF_UNIX;
    qstrncpy(a.sun_path, path.constData(), sizeof(a.sun_path));
    timeval tv{0, 300000};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    QByteArray out;
    if (::connect(fd, reinterpret_cast<sockaddr*>(&a), sizeof a) == 0 && ::write(fd, cmd.constData(), cmd.size()) == cmd.size()) {
        char buf[4096];
        for (ssize_t n; (n = ::read(fd, buf, sizeof buf)) > 0;) out.append(buf, n);
    }
    ::close(fd);
    return out;
}
void Os::minimize() { hypr("/eval MAC.minimize()"); }
void Os::zoom() { hypr("/eval MAC.zoom()"); }
void Os::fullscreen() { hypr("/dispatch hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\" })"); }
// Wayland popup anchored to a rectangle of its parent; the compositor flips or slides it to stay on screen
void Os::placePopup(QObject* w, int x, int y, int rw, int rh, bool beside) {
    w->setProperty("_q_waylandPopupAnchorRect", QRect(x, y, qMax(1, rw), qMax(1, rh)));
    w->setProperty("_q_waylandPopupAnchor", QVariant::fromValue(beside ? Qt::Edges(Qt::RightEdge | Qt::TopEdge) : Qt::Edges(Qt::LeftEdge | Qt::BottomEdge)));
    w->setProperty("_q_waylandPopupGravity", QVariant::fromValue(Qt::Edges(Qt::RightEdge | Qt::BottomEdge)));
    w->setProperty("_q_waylandPopupConstraintAdjustment", uint(beside ? 4 | 2 : 8 | 1 | 2));   // flip x, slide y : flip y, slide x/y
}
void Os::shell(const QStringList& ipc) {
    if (qEnvironmentVariableIsSet("MACOS_TEST")) return;             // a test session must not talk to the real desktop
    run("qs", QStringList{"-p", rice() + "/shell", "ipc", "call"} + ipc);
}

void Os::run(const QString& program, const QStringList& args, const QString& dir) { QProcess::startDetached(program, args, dir); }
void Os::job(const QStringList& cmd, const QJSValue& done) {
    auto* p = new QProcess(this);
    auto end = [p, done](bool ok) {
        const QString out = QString::fromUtf8(p->readAllStandardOutput()).trimmed(), err = QString::fromUtf8(p->readAllStandardError()).trimmed();
        if (done.isCallable()) QJSValue(done).call({ok, out, err.section('\n', -1)});
        p->deleteLater();
    };
    connect(p, &QProcess::finished, this, [end](int code, QProcess::ExitStatus st) { end(code == 0 && st == QProcess::NormalExit); });
    connect(p, &QProcess::errorOccurred, this, [end](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) end(false); });
    p->start(cmd.value(0), cmd.mid(1));
}
void Os::feed(const QStringList& cmd, const QString& input, const QJSValue& done) {
    auto* p = new QProcess(this);
    auto end = [p, done](bool ok) { if (done.isCallable()) QJSValue(done).call({ok, QString::fromUtf8(p->readAllStandardOutput()).trimmed(), QString::fromUtf8(p->readAllStandardError()).trimmed()}); p->deleteLater(); };
    connect(p, &QProcess::finished, this, [end](int c, QProcess::ExitStatus st) { end(c == 0 && st == QProcess::NormalExit); });
    connect(p, &QProcess::errorOccurred, this, [end](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) end(false); });
    p->start(cmd.value(0), cmd.mid(1));
    p->write(input.toUtf8());
    p->closeWriteChannel();
}
bool Os::feedNow(const QStringList& cmd, const QString& input) { QProcess p; p.start(cmd.value(0), cmd.mid(1)); p.write(input.toUtf8()); p.closeWriteChannel(); return p.waitForFinished(5000) && p.exitCode() == 0; }
QVariantList Os::shortcuts() const {
    const QString own = qEnvironmentVariable("RICE_SHORTCUTS"); QFile f(own.isEmpty() ? home() + "/.local/share/rice/shortcuts.json" : own); QVariantList r;
    if (!f.open(QIODevice::ReadOnly)) return r;
    for (const auto& v : QJsonDocument::fromJson(f.readAll()).object()["list"].toArray()) {
        const auto o = v.toObject(); const auto st = o["steps"].toArray(); bool files = QJsonDocument(st).toJson().contains("{Input}");
        if (!st.isEmpty()) for (const auto& k : st[0].toObject()) if (k.toString() == "{Result}") files = true;      // the first step works with what came in
        r << QVariantMap{{"id", o["id"].toString()}, {"name", o["name"].toString()}, {"icon", o["icon"].toString("bolt")}, {"files", files}};
    }
    return r;
}
void Os::topics(const QString& lines, const QJSValue& done) {
    const QString py = home() + "/.local/share/macos-rice/depth/bin/python", m = home() + "/.local/share/macos-rice/models/topics.onnx";
    if (!QFile::exists(py) || !QFile::exists(m)) { if (done.isCallable()) QJSValue(done).call({false, QString(), QString()}); return; }
    auto* p = new QProcess(this);
    connect(p, &QProcess::finished, this, [p, done](int c, QProcess::ExitStatus) { if (done.isCallable()) QJSValue(done).call({c == 0, QString::fromUtf8(p->readAllStandardOutput()), QString()}); p->deleteLater(); });
    p->start("nice", {"-n", "15", py, rice() + "/scripts/topics.py"});
    p->write(lines.toUtf8());
    p->closeWriteChannel();
}
void Os::quick(const QString& a, const QStringList& files, const QJSValue& done) { job(QStringList{rice() + "/scripts/quick.sh", a} + files, done); }
void Os::open(const QString& t) {
    QString s = t;
    if (s.startsWith("file://")) s = QUrl(s).toLocalFile();
    run("xdg-open", {s});
}
void Os::notify(const QString& title, const QString& body, const QString& icon) {
    auto m = QDBusMessage::createMethodCall("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify");
    m << QGuiApplication::applicationDisplayName() << uint(0) << (icon.isEmpty() ? QGuiApplication::desktopFileName() : icon) << title << body << QStringList() << QVariantMap() << -1;
    QDBusConnection::sessionBus().send(m);
}
void    Os::copyText(const QString& t) { QGuiApplication::clipboard()->setText(t); }
QString Os::pasteText() const { return QGuiApplication::clipboard()->text(); }
QString Os::bytes(double n) const {
    if (n < 0) return QStringLiteral("—");
    if (n < 1000) return QString::number(qint64(n)) + (n == 1 ? " byte" : " bytes");
    static const char* u[] = {"KB", "MB", "GB", "TB", "PB"};
    int i = -1;
    do { n /= 1000; i++; } while (n >= 999.5 && i < 4);
    return QString::number(n, 'f', i == 0 || n >= 100 ? 0 : i == 1 ? 1 : 2) + ' ' + u[i];
}
static QSettings& store() {
    static QSettings s(QDir(qEnvironmentVariable("MACOS_STATE", QDir::homePath() + "/.local/state/macos")).filePath(QCoreApplication::applicationName() + ".ini"), QSettings::IniFormat);
    return s;
}
QVariant Os::setting(const QString& k, const QVariant& def) const {
    const QVariant v = store().value(k);
    if (!v.isValid()) return def;
    const auto j = QJsonDocument::fromJson("[" + v.toString().toUtf8() + "]");      // stored as JSON: types survive
    return j.isArray() ? j.toVariant().toList().value(0, def) : def;
}
void Os::setSetting(const QString& k, const QVariant& v) {
    QByteArray j = QJsonDocument::fromVariant(QVariantList{v}).toJson(QJsonDocument::Compact);
    store().setValue(k, QString::fromUtf8(j.mid(1, j.size() - 2)));
}

static QString sockName(const QString& app) {
    return qEnvironmentVariable("XDG_RUNTIME_DIR") + "/macrice-" + app + "-" + qEnvironmentVariable("WAYLAND_DISPLAY").section('/', -1) + ".sock";
}
// plain socket: works before any Qt application exists, so handing over takes about a millisecond
bool Os::forward(const QString& app, const QStringList& args) {
    const QByteArray path = sockName(app).toUtf8();
    const int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    sockaddr_un a{};
    a.sun_family = AF_UNIX;
    qstrncpy(a.sun_path, path.constData(), sizeof(a.sun_path));
    if (fd < 0 || ::connect(fd, reinterpret_cast<sockaddr*>(&a), sizeof a) != 0) { if (fd >= 0) ::close(fd); return false; }
    timeval tv{2, 0};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    const QJsonObject o{{"args", QJsonArray::fromStringList(args)}, {"cwd", QDir::currentPath()}};
    const QByteArray  b = QJsonDocument(o).toJson(QJsonDocument::Compact) + "\n";
    char r[8];
    const bool ok = ::write(fd, b.constData(), b.size()) == b.size() && ::read(fd, r, sizeof r) > 0;
    ::close(fd);
    return ok;
}
void Os::listen(const QString& app) {
    QLocalServer::removeServer(sockName(app));
    m_server.setSocketOptions(QLocalServer::UserAccessOption);
    m_server.listen(sockName(app));
    connect(&m_server, &QLocalServer::newConnection, this, [this] {
        while (QLocalSocket* c = m_server.nextPendingConnection()) {
            connect(c, &QLocalSocket::disconnected, c, &QObject::deleteLater);
            connect(c, &QLocalSocket::readyRead, this, [this, c] {
                while (c->canReadLine()) {
                    const auto o = QJsonDocument::fromJson(c->readLine()).object();
                    QStringList a;
                    for (const auto& v : o["args"].toArray()) a << v.toString();
                    c->write("ok\n");
                    c->flush();
                    emit command(a, o["cwd"].toString());
                }
            });
        }
    });
}
