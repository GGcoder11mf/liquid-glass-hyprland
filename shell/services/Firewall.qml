pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// firewalld, switched on and off. Reading needs no rights; changes ask for the password (polkit).
Singleton {
    id: root
    property bool here: false
    property bool on: false
    property bool busy: act.running
    property var open: []
    readonly property var services: [
        { id: "kdeconnect", name: "Phone link", sub: "KDE Connect: files, messages, clipboard" },
        { id: "mdns", name: "Find devices nearby", sub: "Printers, speakers and computers on this network" },
        { id: "samba", name: "File sharing", sub: "Windows and Mac shared folders" },
        { id: "ssh", name: "Remote login", sub: "SSH" }]
    function read(): void { look.running = false; look.running = true; }
    Process {
        id: look
        command: ["sh", "-c", 'command -v firewall-cmd >/dev/null || exit 0; echo here; systemctl is-active firewalld; z=$(sed -n "s/^DefaultZone=//p" /etc/firewalld/firewalld.conf 2>/dev/null); { systemctl -q is-active firewalld && firewall-cmd --list-services 2>/dev/null; } || sed -n "s/.*service name=\\"\\([^\\"]*\\)\\".*/\\1/p" "/etc/firewalld/zones/$z.xml" 2>/dev/null']
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); root.here = l[0] === "here"; root.on = l[1] === "active"; root.open = l.slice(2).join(" ").split(/\s+/).filter(x => x); } }
    }
    Process { id: act; onExited: root.read() }
    function set(v: bool): void { act.command = ["pkexec", "systemctl", v ? "enable" : "disable", "--now", "firewalld"]; act.running = true; }
    function allow(id: string, v: bool): void {
        act.command = ["pkexec", "sh", "-c", 'firewall-cmd --permanent "$1" && firewall-cmd "$1"', "allow", (v ? "--add-service=" : "--remove-service=") + id]; act.running = true;
    }
}
