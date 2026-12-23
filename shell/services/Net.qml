pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkManager state via nmcli (wired + Wi-Fi), polled; Wi-Fi list refreshed while the menu is open.
Singleton {
    id: root

    property bool wired: false
    property string wiredName: ""
    property bool wifiOn: false
    property bool hasWifi: false
    property string ssid: ""
    property int strength: 0
    property var networks: []                // [{ ssid, signal, secure, active }]
    property bool scanning: false
    readonly property bool online: wired || ssid !== ""
    readonly property string icon: wired ? "lan" : !wifiOn ? "wifi_off" : ssid === "" ? "wifi_find"
        : strength > 66 ? "wifi" : strength > 33 ? "wifi_2_bar" : "wifi_1_bar"
    readonly property string label: wired ? "Ethernet" : wifiLabel
    readonly property string wifiLabel: !wifiOn ? "Off" : ssid || "Not Connected"

    function poll(): void { status.running = true; }
    function scan(): void { if (!list.running) { scanning = true; list.running = true; } }
    function setWifi(on: bool): void {
        wifiOn = on;
        Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"]);
        pollSoon.restart();
    }
    function connect(ssid: string): void {
        // known or open networks connect directly; secured new ones need the password dialog of the
        // NetworkManager applet / nmtui, so fall back to that
        Quickshell.execDetached(["sh", "-c", `nmcli -w 15 device wifi connect '${ssid.replace(/'/g, "'\\''")}' || foot -e nmtui-connect`]);
        pollSoon.restart();
    }
    function disconnect(): void { Quickshell.execDetached(["sh", "-c", "nmcli device disconnect $(nmcli -t -f DEVICE,TYPE device | awk -F: '$2==\"wifi\"{print $1; exit}')"]); pollSoon.restart(); }

    // event-driven: NetworkManager tells us when anything changes; a slow poll keeps the signal strength fresh
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.poll() }
    Timer { id: pollSoon; interval: 600; onTriggered: root.poll() }
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nmcli", "monitor"]   // dies with the shell, even on SIGKILL
        stdout: SplitParser { onRead: pollSoon.restart() }
    }

    Process {
        id: status
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device; echo '--'; nmcli radio wifi; echo '--'; nmcli -t -f ACTIVE,SSID,SIGNAL device wifi list --rescan no 2>/dev/null | grep '^yes' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("--\n");
                const devs = (parts[0] ?? "").trim().split("\n").map(l => l.split(":"));
                const eth = devs.find(d => d[0] === "ethernet" && d[1] === "connected");
                root.wired = !!eth;
                root.wiredName = eth?.[2] ?? "";
                root.hasWifi = devs.some(d => d[0] === "wifi");
                root.wifiOn = (parts[1] ?? "").trim() === "enabled";
                const act = (parts[2] ?? "").trim().split(":");
                root.ssid = act.length >= 3 ? act[1] : "";
                root.strength = act.length >= 3 ? Number(act[2]) : 0;
            }
        }
    }
    Process {
        id: list
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = new Set();
                const out = [];
                for (const l of text.trim().split("\n")) {
                    const f = l.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":"));
                    if (f.length < 4 || !f[1] || seen.has(f[1])) continue;
                    seen.add(f[1]);
                    out.push({ ssid: f[1], signal: Number(f[2]), secure: f[3] !== "" && f[3] !== "--", active: f[0] === "yes" });
                }
                root.networks = out.sort((a, b) => (b.active - a.active) || (b.signal - a.signal)).slice(0, 12);
                root.scanning = false;
            }
        }
    }
}
