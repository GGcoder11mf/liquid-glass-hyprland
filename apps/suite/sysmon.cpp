#include "sysmon.h"
#include <QDateTime>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <csignal>
#include <dirent.h>
#include <fcntl.h>
#include <pwd.h>
#include <sys/stat.h>
#include <unistd.h>
static QByteArray slurp(const char* p) { const int fd = open(p, O_RDONLY | O_CLOEXEC); if (fd < 0) return {}; QByteArray b; char t[8192]; for (ssize_t n; (n = read(fd, t, sizeof t)) > 0;) b.append(t, n); close(fd); return b; }
static QByteArray slurp(const QString& p) { return slurp(QFile::encodeName(p).constData()); }
SysMon::SysMon(QObject* p) : QAbstractListModel(p), m_hz(sysconf(_SC_CLK_TCK)), m_page(sysconf(_SC_PAGESIZE)), m_cores(sysconf(_SC_NPROCESSORS_ONLN)) {
    connect(&m_t, &QTimer::timeout, this, &SysMon::sample);
    m_t.setInterval(m_int);
    QString cpu; int phys = 0;
    for (const auto& l : slurp("/proc/cpuinfo").split('\n')) { if (l.startsWith("model name") && cpu.isEmpty()) cpu = QString::fromUtf8(l.mid(l.indexOf(':') + 2)); if (l.startsWith("cpu cores")) phys = l.mid(l.indexOf(':') + 2).toInt(); }
    m_host = {{"cpu", cpu.simplified()}, {"cores", phys}, {"threads", m_cores}, {"kernel", QSysInfo::kernelVersion()}, {"os", QSysInfo::prettyProductName()}, {"host", QSysInfo::machineHostName()}, {"gpu", QFile::exists("/usr/bin/nvidia-smi")}};
    // icon of every installed app by its program name
    for (const auto& d : QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation)) for (const auto& i : QDir(d).entryInfoList({"*.desktop"}, QDir::Files)) {
        QFile f(i.filePath()); if (!f.open(QIODevice::ReadOnly)) continue;
        QString ex, ic; bool main = false;
        while (!f.atEnd()) { const QString l = QString::fromUtf8(f.readLine()).trimmed(); if (l.startsWith('[')) main = l == "[Desktop Entry]"; else if (main && l.startsWith("Exec=")) ex = l.mid(5); else if (main && l.startsWith("Icon=")) ic = l.mid(5); }
        const auto w = ex.split(' ', Qt::SkipEmptyParts); QString b;
        for (const auto& x : w) { if (x == "env" || x.contains('=') || x == "sh" || x.startsWith('-')) continue; b = QString(x).remove('"').section('/', -1); break; }
        if (!b.isEmpty() && !m_icons.contains(b)) m_icons[b] = ic;
        const QString id = i.completeBaseName().section('.', -1).toLower(); if (!m_icons.contains(id)) m_icons[id] = ic;
    }
}
SysMon::~SysMon() { if (m_smi) { m_smi->disconnect(this); m_smi->kill(); m_smi->waitForFinished(200); } }
void SysMon::setActive(bool v) { m_active = v; if (v) { sample(); QTimer::singleShot(300, this, &SysMon::sample); m_t.start(); } else m_t.stop(); setGpu(m_gpuOn); }
void SysMon::setGpu(bool v) {
    m_gpuOn = v;
    if (v && m_active && !m_smi && m_host["gpu"].toBool()) {
        m_smi = new QProcess(this);
        connect(m_smi, &QProcess::readyReadStandardOutput, this, [this] { while (m_smi->canReadLine()) { const auto l = QString::fromUtf8(m_smi->readLine()).split(','); if (l.size() < 7) continue; m_now["gpuName"] = l[0].trimmed(); m_now["gpu"] = l[1].toDouble(); m_now["gpuMem"] = l[2].toDouble() * 1048576; m_now["gpuTotal"] = l[3].toDouble() * 1048576; m_now["gpuTemp"] = l[4].toDouble(); m_now["gpuPower"] = l[5].toDouble(); m_now["gpuFan"] = l[6].toDouble(); push("gpu", l[1].toDouble()); push("gpuMem", l[3].toDouble() > 0 ? 100 * l[2].toDouble() / l[3].toDouble() : 0); emit tick(); } });
        m_smi->start("nvidia-smi", {"--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,fan.speed", "--format=csv,noheader,nounits", "-l", QString::number(qMax(1, m_int / 1000))});
    } else if ((!v || !m_active) && m_smi) { m_smi->disconnect(this); m_smi->kill(); m_smi->deleteLater(); m_smi = nullptr; }
}
void SysMon::sample() {
    const qint64 t = QDateTime::currentMSecsSinceEpoch(); const double dt = m_at ? qMax(0.05, (t - m_at) / 1000.0) : 0; m_at = t;
    // CPU
    QVector<QVector<quint64>> c; QVariantList per; double total = 0, sys = 0;
    for (const auto& l : slurp("/proc/stat").split('\n')) { if (!l.startsWith("cpu")) break; QVector<quint64> v; for (const auto& x : l.simplified().split(' ').mid(1)) v << x.toULongLong(); c << v; }
    for (int i = 0; i < c.size() && m_cpu.size() == c.size(); i++) { quint64 a = 0, idle = c[i][3] + c[i][4] - m_cpu[i][3] - m_cpu[i][4], s = c[i][2] - m_cpu[i][2]; for (int k = 0; k < 8; k++) a += c[i][k] - m_cpu[i][k]; const double u = a ? 100.0 * (a - idle) / a : 0; if (!i) { total = u; sys = a ? 100.0 * s / a : 0; } else per << u; }
    const bool first = m_cpu.isEmpty(); m_cpu = c;
    // memory
    QHash<QByteArray, double> m; for (const auto& l : slurp("/proc/meminfo").split('\n')) { const int k = l.indexOf(':'); if (k > 0) m[l.left(k)] = l.mid(k + 1).simplified().split(' ').first().toDouble() * 1024; }
    const double used = m["MemTotal"] - m["MemAvailable"];
    // network and disks
    quint64 rx = 0, tx = 0, dr = 0, dw = 0; const auto net = slurp("/proc/net/dev").split('\n');
    for (int i = 2; i < net.size(); i++) { const int k = net[i].indexOf(':'); if (k < 0) continue; const QByteArray n = net[i].left(k).trimmed(); if (n == "lo" || n.startsWith("veth") || n.startsWith("docker") || n.startsWith("br-") || n.startsWith("virbr") || n.startsWith("tun") || n.startsWith("wg")) continue; const auto v = net[i].mid(k + 1).simplified().split(' '); rx += v[0].toULongLong(); tx += v[8].toULongLong(); }
    for (const auto& l : slurp("/proc/diskstats").split('\n')) { const auto v = l.simplified().split(' '); if (v.size() < 10 || v[2].startsWith("loop") || v[2].startsWith("zram") || v[2].startsWith("dm-") || !QFile::exists("/sys/block/" + QString::fromLatin1(v[2]))) continue; dr += v[5].toULongLong() * 512; dw += v[9].toULongLong() * 512; }
    if (dt > 0 && !first) { m_now["rx"] = (rx - m_rx) / dt; m_now["tx"] = (tx - m_tx) / dt; m_now["dr"] = (dr - m_dr) / dt; m_now["dw"] = (dw - m_dw) / dt; for (const char* k : {"rx", "tx", "dr", "dw"}) push(k, m_now[k].toDouble()); push("cpu", total); push("sys", sys); push("mem", m["MemTotal"] > 0 ? 100 * used / m["MemTotal"] : 0); }
    m_rx = rx; m_tx = tx; m_dr = dr; m_dw = dw;
    m_now["rxAll"] = double(rx); m_now["txAll"] = double(tx); m_now["drAll"] = double(dr); m_now["dwAll"] = double(dw);
    m_now["cpu"] = total; m_now["sys"] = sys; m_now["cores"] = per; m_now["mem"] = used; m_now["memTotal"] = m["MemTotal"]; m_now["cached"] = m["Cached"] + m["SReclaimable"] - m["Shmem"]; m_now["free"] = m["MemFree"]; m_now["swap"] = m["SwapTotal"] - m["SwapFree"]; m_now["swapTotal"] = m["SwapTotal"];
    const auto la = slurp("/proc/loadavg").split(' '); m_now["load"] = QString::fromLatin1(la.value(0) + "  " + la.value(1) + "  " + la.value(2)); const double up = slurp("/proc/uptime").split(' ').value(0).toDouble(); m_now["uptime"] = up;
    static QString hw; if (hw.isNull()) { hw = ""; for (const auto& d : QDir("/sys/class/hwmon").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) { const auto n = slurp("/sys/class/hwmon/" + d + "/name").trimmed(); if (n == "k10temp" || n == "coretemp" || n == "zenpower") hw = "/sys/class/hwmon/" + d + "/temp1_input"; } } if (!hw.isEmpty()) m_now["temp"] = slurp(hw).toDouble() / 1000;
    QVariantList vols; QStringList seen; for (const auto& v : QStorageInfo::mountedVolumes()) { if (!v.isValid() || !v.device().startsWith("/dev/") || seen.contains(QString::fromUtf8(v.device())) || v.rootPath().startsWith("/boot")) continue; seen << QString::fromUtf8(v.device()); vols << QVariantMap{{"name", v.rootPath() == "/" ? "System" : v.displayName().section('/', -1)}, {"path", v.rootPath()}, {"total", double(v.bytesTotal())}, {"free", double(v.bytesAvailable())}, {"fs", QString::fromUtf8(v.fileSystemType())}}; } m_now["volumes"] = vols;
    // processes
    for (auto& x : m_p) x.seen = false;
    int threads = 0; const uint me = getuid();
    if (DIR* d = opendir("/proc")) {
        while (dirent* e = readdir(d)) {
            const int pid = atoi(e->d_name); if (pid <= 0) continue;
            char b[64]; snprintf(b, sizeof b, "/proc/%d/stat", pid); const QByteArray s = slurp(b); const int o = s.indexOf('('), r = s.lastIndexOf(')'); if (o < 0 || r < 0) continue;
            const auto f = s.mid(r + 2).split(' '); if (f.size() < 22) continue;
            const quint64 start = f[19].toULongLong(); auto it = m_p.find(pid);
            if (it == m_p.end() || it->start != start) {
                Proc n; n.pid = pid; n.start = start; n.name = QString::fromUtf8(s.mid(o + 1, r - o - 1)); snprintf(b, sizeof b, "/proc/%d/cmdline", pid); n.cmd = QString::fromUtf8(slurp(b).replace('\0', ' ')).trimmed();
                const QString a0 = n.cmd.section(' ', 0, 0).section('/', -1); if (n.name.size() == 15 && a0.startsWith(n.name)) n.name = a0;        // the kernel cuts names at 15 characters
                struct stat st; snprintf(b, sizeof b, "/proc/%d", pid); if (stat(b, &st) == 0) n.uid = st.st_uid; if (!m_users.contains(n.uid)) { const passwd* pw = getpwuid(n.uid); m_users[n.uid] = pw ? QString::fromUtf8(pw->pw_name) : QString::number(n.uid); } n.user = m_users[n.uid];
                n.icon = m_icons.value(a0, m_icons.value(n.name, m_icons.value(n.name.toLower()))); n.ticks = f[11].toULongLong() + f[12].toULongLong(); it = m_p.insert(pid, n);
            }
            Proc& p = *it; p.seen = true; const quint64 tk = f[11].toULongLong() + f[12].toULongLong(); p.cpu = dt > 0 ? 100.0 * (tk - p.ticks) / m_hz / dt : 0; p.ticks = tk; p.time = double(tk) / m_hz; p.state = QString::fromLatin1(f[0]); p.ppid = f[1].toInt(); p.threads = f[17].toInt(); threads += p.threads;
            snprintf(b, sizeof b, "/proc/%d/statm", pid); const auto sm = slurp(b).split(' '); p.mem = sm.size() > 2 ? double(qMax<qint64>(0, sm[1].toLongLong() - sm[2].toLongLong())) * m_page : 0;    // memory of its own, without shared parts
            if (p.uid == me) { snprintf(b, sizeof b, "/proc/%d/io", pid); quint64 rb = 0, wb = 0; for (const auto& l : slurp(b).split('\n')) { if (l.startsWith("read_bytes")) rb = l.mid(12).toULongLong(); if (l.startsWith("write_bytes")) wb = l.mid(13).toULongLong(); } if (p.rb || p.wb) { p.read = dt > 0 ? (rb - p.rb) / dt : 0; p.write = dt > 0 ? (wb - p.wb) / dt : 0; } p.rb = rb; p.wb = wb; }
        }
        closedir(d);
    }
    m_p.removeIf([](const auto& i) { return !i.value().seen; });
    m_now["procs"] = int(m_p.size()); m_now["threads"] = threads;
    arrange(); emit tick();
}
void SysMon::arrange() {
    QVector<int> r; const uint me = getuid();
    for (const auto& p : std::as_const(m_p)) { if (m_scope == "mine" && p.uid != me) continue; if (m_scope == "apps" && (p.uid != me || p.icon.isEmpty())) continue; if (!m_filter.isEmpty() && !p.name.contains(m_filter, Qt::CaseInsensitive) && !p.cmd.contains(m_filter, Qt::CaseInsensitive) && QString::number(p.pid) != m_filter) continue; r << p.pid; }
    std::sort(r.begin(), r.end(), [this](int a, int b) { const Proc &x = m_p[a], &y = m_p[b]; int c = 0; const auto cmp = [](auto p, auto q) { return p < q ? -1 : p > q ? 1 : 0; }; if (m_sort == "name") c = x.name.compare(y.name, Qt::CaseInsensitive); else if (m_sort == "mem") c = cmp(x.mem, y.mem); else if (m_sort == "disk") c = cmp(x.read + x.write, y.read + y.write); else if (m_sort == "threads") c = cmp(x.threads, y.threads); else if (m_sort == "time") c = cmp(x.time, y.time); else if (m_sort == "pid") c = cmp(x.pid, y.pid); else if (m_sort == "user") c = x.user.compare(y.user); else c = cmp(x.cpu, y.cpu); if (!c) return m_sort == "cpu" ? x.time != y.time ? x.time > y.time : a < b : a < b; return m_desc ? c > 0 : c < 0; });
    // keep the view steady: same number of rows → only the data changes
    if (r.size() > m_rows.size()) { beginInsertRows({}, m_rows.size(), r.size() - 1); m_rows = r; endInsertRows(); } else if (r.size() < m_rows.size()) { beginRemoveRows({}, r.size(), m_rows.size() - 1); m_rows = r; endRemoveRows(); } else m_rows = r;
    if (!m_rows.isEmpty()) emit dataChanged(index(0), index(m_rows.size() - 1));
}
QHash<int, QByteArray> SysMon::roleNames() const { return {{257, "pid"}, {258, "name"}, {259, "cpu"}, {260, "mem"}, {261, "threads"}, {262, "user"}, {263, "disk"}, {264, "time"}, {265, "icon"}, {266, "pstate"}}; }
QVariant SysMon::data(const QModelIndex& i, int r) const { const auto it = m_p.constFind(m_rows.value(i.row())); if (it == m_p.cend()) return {}; const Proc& p = *it; switch (r) { case 257: return p.pid; case 258: return p.name; case 259: return p.cpu; case 260: return p.mem; case 261: return p.threads; case 262: return p.user; case 263: return p.read + p.write; case 264: return p.time; case 265: return p.icon; case 266: return p.state; } return {}; }
QVariantMap SysMon::detail(int pid) const { const auto it = m_p.constFind(pid); if (it == m_p.cend()) return {}; const Proc& p = *it; const double up = slurp("/proc/uptime").split(' ').value(0).toDouble(); return {{"pid", pid}, {"name", p.name}, {"cmd", p.cmd}, {"user", p.user}, {"icon", p.icon}, {"threads", p.threads}, {"cpu", p.cpu}, {"mem", p.mem}, {"read", p.read}, {"write", p.write}, {"exe", QFile::symLinkTarget(QString("/proc/%1/exe").arg(pid))}, {"cwd", QFile::symLinkTarget(QString("/proc/%1/cwd").arg(pid))}, {"parent", m_p.value(p.ppid).name}, {"ppid", p.ppid}, {"started", QDateTime::currentDateTime().addMSecs(-qint64((up - double(p.start) / m_hz) * 1000))}, {"mine", p.uid == getuid()}}; }
QString SysMon::kill(int pid, bool force) { const auto it = m_p.constFind(pid); if (it == m_p.cend() || pid <= 1) return "The process has already ended"; const auto s = slurp(QString("/proc/%1/stat").arg(pid)); if (s.mid(s.lastIndexOf(')') + 2).split(' ').value(19).toULongLong() != it->start) return "The process has already ended"; if (::kill(pid, force ? SIGKILL : SIGTERM) != 0) return errno == EPERM ? "This process belongs to the system or another user, so you can’t quit it" : QString::fromLocal8Bit(strerror(errno)); QTimer::singleShot(400, this, &SysMon::sample); return {}; }
