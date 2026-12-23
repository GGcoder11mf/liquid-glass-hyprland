pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Static machine facts for "About This Computer" + the user's name/avatar.
Singleton {
    id: root
    property string host: ""
    property string distro: "Linux"
    property string kernel: ""
    property string cpu: ""
    property string gpu: ""
    property string memory: ""
    property string disk: ""
    property string display: ""
    property string uptime: ""
    property string userName: Quickshell.env("USER") ?? ""
    readonly property string login: Quickshell.env("USER") ?? ""
    readonly property string avatar: Quickshell.env("MACOS_FACE") || Quickshell.env("HOME") + "/.face"
    property int faceRev: 0                  // the picture was changed
    readonly property string avatarUrl: "file://" + avatar + (faceRev ? "?" + faceRev : "")

    function refresh(): void { info.running = true; }
    Component.onCompleted: refresh()

    Process {
        id: info
        command: ["sh", "-c", [
            "cat /etc/hostname 2>/dev/null || hostname",
            ". /etc/os-release; echo \"${PRETTY_NAME:-$NAME}\"",
            "uname -r",
            "grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//;s/ with .*//;s/(R)//g;s/(TM)//g;s/ CPU//;s/  */ /g'",
            "lspci 2>/dev/null | grep -Ei 'vga|3d' | head -1 | sed -E 's/.*: //;s/ \\(rev.*//;s/Corporation //;s/\\[//g;s/\\]//g'",
            "awk '/MemTotal/ {printf \"%.0f GB\", $2/1048576}' /proc/meminfo",
            "df -h --output=size,avail / | tail -1 | awk '{print $2 \" available of \" $1}'",
            "getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1",
            "uptime -p | sed 's/^up //'",
        ].join("; echo '\x1f'; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.split("\x1f\n").map(s => s.trim());
                root.host = f[0] ?? "";
                root.distro = f[1] || "Linux";
                root.kernel = f[2] ?? "";
                root.cpu = f[3] ?? "";
                root.gpu = f[4] ?? "";
                root.memory = f[5] ?? "";
                root.disk = f[6] ?? "";
                if (f[7]) root.userName = f[7];
                root.uptime = f[8] ?? "";
            }
        }
    }
}
