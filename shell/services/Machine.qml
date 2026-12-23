pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Things that belong to the computer rather than to this desktop: clock, time zone, language, accounts. Reading is free; a change goes
// through the system's own services and its password prompt. In the test session changes are only written to a log.
Singleton {
    id: root
    readonly property bool test: Quickshell.env("MACOS_TEST") === "1"
    property bool ntp: true
    property bool synced: false
    property string zone: ""
    property string lang: ""
    property string region: ""
    property bool restart: false             // a new language waits for the next start
    property var zones: []                   // [{ value, label, sub }]
    property var locales: []
    property var users: []                   // [{ login, uid, name, home, admin, me }]
    property string error: ""
    readonly property bool busy: act.running
    signal done(string what, bool ok)

    function read(): void { look.running = false; look.running = true; }
    function lists(): void { if (!zones.length) long.running = true; }
    function nameOf(code: string): string {
        const l = Qt.locale(code.replace(/[.@].*/, "")); if (l.name === "C") return "";
        const c = s => s ? s[0].toUpperCase() + s.slice(1) : s;
        return c(l.nativeLanguageName) + " (" + (l.nativeTerritoryName || l.nativeCountryName || code.replace(/[.@].*/, "").split("_")[1] || "") + ")";
    }
    Process {
        id: look
        command: ["sh", "-c", 'timedatectl show -p Timezone -p NTP -p NTPSynchronized; . /etc/locale.conf 2>/dev/null; echo "LANG=$LANG"; echo "REGION=${LC_TIME:-$LANG}"; w=",$(getent group wheel | cut -d: -f4),"; getent passwd | while IFS=: read -r n x u g f h s; do [ "$u" -ge 1000 ] && [ "$u" -lt 60000 ] || continue; case "$w" in *",$n,"*) a=1;; *) a=0;; esac; echo "USER=$n|$u|${f%%,*}|$h|$a"; done']
        stdout: StdioCollector { onStreamFinished: {
            const us = [];
            for (const l of text.trim().split("\n")) {
                const i = l.indexOf("="), k = l.slice(0, i), v = l.slice(i + 1);
                if (k === "Timezone") root.zone = v; else if (k === "NTP") root.ntp = v === "yes"; else if (k === "NTPSynchronized") root.synced = v === "yes";
                else if (k === "LANG") root.lang = v; else if (k === "REGION") root.region = v;
                else if (k === "USER") { const f = v.split("|"); us.push({ login: f[0], uid: Number(f[1]), name: f[2] || f[0], home: f[3], admin: f[4] === "1", me: f[0] === Sys.login }); }
            }
            root.users = us.sort((a, b) => b.me - a.me || a.uid - b.uid);
        } }
    }
    Process {
        id: long
        command: ["sh", "-c", 'timedatectl list-timezones; echo ---; sed -n "s/ UTF-8$//p" /usr/share/i18n/SUPPORTED']
        stdout: StdioCollector { onStreamFinished: {
            const [z, l] = text.split("---\n").map(x => x.trim().split("\n"));
            root.zones = z.filter(x => x.includes("/") && !x.startsWith("Etc/")).map(x => { const p = x.split("/"); return { value: x, label: p[p.length - 1].replace(/_/g, " "), sub: p.slice(0, -1).join(", ").replace(/_/g, " ") }; }).sort((a, b) => a.label.localeCompare(b.label));
            root.locales = l.filter(x => !x.includes("@")).map(x => ({ value: x, label: root.nameOf(x), sub: x.replace(".UTF-8", "") })).filter(x => x.label).sort((a, b) => a.label.localeCompare(b.label));
        } }
    }

    // ── changes ──
    property string doing: ""
    property string feed: ""
    function run(what: string, cmd: var, input: string): bool {
        if (act.running) return false;
        doing = what; error = ""; feed = input || "";
        act.command = test ? ["sh", "-c", '{ printf "%s\\n" "$*"; echo "lines given: $(wc -l)"; } >> "$MACOS_STATE/privileged.log"', "run"].concat(cmd) : cmd;
        act.stdinEnabled = true; act.running = true; return true;
    }
    Process {
        id: act
        stdinEnabled: true
        onStarted: { if (root.feed) write(root.feed); root.feed = ""; stdinEnabled = false; }
        stderr: StdioCollector { id: err }
        onExited: code => {
            root.error = code === 0 || code === 126 ? "" : (err.text.trim().split("\n").pop() || "It didn’t work.").replace(/^\w+: /, "");
            if (code === 0 && root.doing === "language") root.restart = true;
            root.done(root.doing, code === 0); root.read(); Sys.refresh();
        }
    }
    function setNtp(v: bool): void { run("ntp", ["timedatectl", "set-ntp", v ? "true" : "false"], ""); }
    function setZone(z: string): void { run("zone", ["timedatectl", "set-timezone", z], ""); }
    function setTime(t: string): void { run("time", ["timedatectl", "set-time", t], ""); }
    function setLanguage(l: string, r: string): void {
        run("language", ["pkexec", "sh", "-c", 'for x in "$1" "$2"; do case "$x" in *[!A-Za-z0-9_.-]*|"") exit 2;; esac; grep -qx "$x UTF-8 *" /etc/locale.gen || { printf "%s UTF-8\\n" "$x" >> /etc/locale.gen; g=1; }; done; [ -z "$g" ] || locale-gen >/dev/null || exit 1; set -- "$1" "$2" LC_TIME LC_NUMERIC LC_MONETARY LC_MEASUREMENT LC_PAPER LC_ADDRESS LC_TELEPHONE LC_NAME LC_IDENTIFICATION; l=$1 r=$2; shift 2; a="LANG=$l"; for k; do a="$a $k=$r"; done; exec localectl set-locale $a', "language", l, r], "");
    }
    // accounts: names and passwords never go onto a command line another program could read, only through a pipe
    readonly property var goodLogin: /^[a-z_][a-z0-9_-]{0,30}$/
    function setName(n: string): void { run("name", ["busctl", "call", "--system", "org.freedesktop.Accounts", "/org/freedesktop/Accounts/User" + users.find(u => u.me).uid, "org.freedesktop.Accounts.User", "SetRealName", "s", n.replace(/[:,\n]/g, "").trim()], ""); }
    function setPassword(old: string, now: string): void { run("password", ["passwd"], old + "\n" + now + "\n" + now + "\n"); }
    function addUser(login: string, name: string, pass: string, admin: bool): void {
        if (!goodLogin.test(login)) return;
        run("add", ["pkexec", "sh", "-c", 'IFS= read -r p; IFS= read -r n; useradd -m -s /bin/bash -c "$n" ${2:+-G wheel} -- "$1" || exit 1; printf "%s:%s\\n" "$1" "$p" | chpasswd || { userdel -r -- "$1" 2>/dev/null; exit 1; }', "add", login, admin ? "1" : ""], pass + "\n" + name.replace(/[:,\n]/g, "").trim() + "\n");
    }
    function setAdmin(login: string, v: bool): void { run("admin", ["pkexec", "gpasswd", v ? "-a" : "-d", login, "wheel"], ""); }
    function removeUser(login: string): void { run("remove", ["pkexec", "userdel", "--", login], ""); }

    // the picture: cut to a square, the old one is kept beside the settings
    function setPicture(path: string): void {
        pic.command = ["sh", "-c", 's="$HOME/.local/state/macos"; f="${MACOS_FACE:-$HOME/.face}"; [ -e "$f" ] && [ ! -e "$s/face-before" ] && cp -L "$f" "$s/face-before"; magick "$1[0]" -auto-orient -resize 512x512^ -gravity center -extent 512x512 -strip "png:$f.new" && mv "$f.new" "$f" || exit 1; [ -n "$MACOS_TEST" ] || busctl call --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" org.freedesktop.Accounts.User SetIconFile s "$f" >/dev/null 2>&1; exit 0', "pic", path];
        pic.running = true;
    }
    function choosePicture(): void { ask.running = true; }
    Process { id: pic; onExited: Sys.faceRev++ }
    Process { id: ask; command: ["python3", "-I", Quickshell.shellPath("../scripts/pick.py"), "Choose a picture", "image/*"]; stdout: StdioCollector { onStreamFinished: if (text.trim()) root.setPicture(text.trim()) } }
}
