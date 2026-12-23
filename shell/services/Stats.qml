pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU / memory / disk / temperature. Only sampled while a widget shows them (`users` > 0).
Singleton {
    id: root
    property int users: 0
    property real cpu: 0
    property real mem: 0
    property real disk: 0
    property string memText: ""
    property string diskText: ""
    property int temp: 0
    property var past: []                    // [cpu, mem], newest last, three minutes
    property var _last: null
    readonly property bool active: users > 0 && !Windows.fullscreen && !Shell.locked

    FileView { id: stat; path: "/proc/stat"; blockLoading: true }
    FileView { id: memf; path: "/proc/meminfo"; blockLoading: true }
    Timer {
        interval: 3000; repeat: true; running: root.active; triggeredOnStart: true
        onTriggered: {
            stat.reload(); memf.reload();
            const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], total = f.slice(0, 8).reduce((a, b) => a + b, 0);
            if (root._last && total > root._last.total) root.cpu = 1 - (idle - root._last.idle) / (total - root._last.total);
            root._last = { idle: idle, total: total };
            const m = memf.text(), g = k => Number(m.match(new RegExp(k + ":\\s+(\\d+)"))?.[1] ?? 0) / 1048576;
            const t = g("MemTotal"), u = t - g("MemAvailable");
            root.mem = t ? u / t : 0; root.memText = u.toFixed(1) + " GB";
            root.past = root.past.slice(-59).concat([[root.cpu, root.mem]]);
        }
    }
    Timer { interval: 30000; repeat: true; running: root.active; triggeredOnStart: true; onTriggered: slow.running = true }
    Process {
        id: slow
        command: ["sh", "-c", "df -B1 --output=size,avail / | tail -1; for h in /sys/class/hwmon/*; do case $(cat $h/name) in k10temp|coretemp|zenpower) cat $h/temp1_input; break;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n"), d = l[0].trim().split(/\s+/).map(Number);
                root.disk = 1 - d[1] / d[0];
                root.diskText = Math.round(d[1] / 1e9) + " GB free";
                root.temp = Math.round(Number(l[1] ?? 0) / 1000);
            }
        }
    }
}
