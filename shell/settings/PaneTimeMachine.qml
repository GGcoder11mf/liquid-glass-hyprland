import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    readonly property var now: Backup.now
    readonly property bool there: Backup.disk !== null
    property bool leave: false
    Component.onCompleted: Backup.look()
    Timer { interval: 4000; running: true; repeat: true; onTriggered: Backup.look() }            // a disk that is plugged in now
    SystemClock { id: clk; precision: SystemClock.Minutes }
    function when(t: real): string {
        const d = new Date(t * 1000), m = Math.max(0, Math.round((clk.date.getTime() / 1000 - t) / 60));
        return m < 1 ? "just now" : m < 60 ? m + (m === 1 ? " minute ago" : " minutes ago") : d.toDateString() === clk.date.toDateString() ? "today at " + Qt.formatTime(d, Prefs.clock24h ? "HH:mm" : "h:mm ap") : Qt.formatDate(d, "d MMMM yyyy");
    }
    Group {
        footer: Backup.set ? "" : "Every hour what has changed in your home folder is copied to the disk you choose, so that you can go back: hourly for a day, daily for a month, then weekly. When the disk is full, the oldest backups go. Games, caches and other things that can be downloaded again are left out."
        Item {
            width: parent.width; height: Math.max(88, words.implicitHeight + 32)
            Rectangle {
                id: badge
                x: 16; width: 56; height: 56; radius: 14; anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient { GradientStop { position: 0; color: Backup.set && pane.now.stage === "failed" ? "#ffb340" : "#5ee2b0" } GradientStop { position: 1; color: Backup.set && pane.now.stage === "failed" ? "#f08a00" : "#0f9d74" } }
                Sym { id: arrow; anchors.centerIn: parent; size: 36; fill: 1; color: "white"; text: Backup.set && pane.now.stage === "failed" ? "priority_high" : "history"; RotationAnimator on rotation { from: 360; to: 0; duration: 3600; loops: Animation.Infinite; running: Backup.running && !Prefs.reduceMotion; onRunningChanged: if (!running) arrow.rotation = 0 } }
            }
            Column {
                id: words
                x: 86; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - acts.width - 28; spacing: 3
                Txt { width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 16; font.weight: Font.DemiBold; text: !Backup.set ? "No backup yet" : Backup.running ? "Backing up" : pane.now.stage === "failed" ? "The last backup was not finished" : pane.now.latest ? "Your files are backed up" : "Waiting for the first backup" }
                Txt {
                    visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; color: Theme.text2; font.pixelSize: Theme.textSm
                    text: !Backup.set ? "Choose a disk below." : Backup.running ? (pane.now.done > pane.now.total && pane.now.total > 0 ? Backup.size(pane.now.done) + ", " + (pane.now.files ?? 0) + " files" : pane.now.total > 0 ? Backup.size(pane.now.done) + " of about " + Backup.size(pane.now.total) + ", " + (pane.now.files ?? 0).toLocaleString(Qt.locale(), "f", 0) + " files" : "Counting files…")
                        : (pane.now.stage === "failed" ? pane.now.error + " " : "") + (pane.now.latest ? "Last " + pane.when(pane.now.latest) + (pane.now.stage === "done" ? ", " + Backup.size(pane.now.added) + " new" : "") + "." : Prefs.tmAuto && pane.there && pane.now.stage !== "failed" ? "It starts by itself in a few minutes." : "") + (!pane.there && Backup.looked ? " It goes on when “" + Prefs.tmName + "” is connected." : "")
                }
                Rectangle { visible: Backup.running; width: parent.width; height: 6; radius: 3; color: Theme.fill; Rectangle { height: 6; radius: 3; color: Theme.accent; width: Math.max(6, parent.width * Math.max(0, Backup.frac)); Behavior on width { NumberAnimation { duration: 400 } } } }
            }
            Row { id: acts; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8; SButton { visible: Backup.set; enabled: Backup.running || pane.there; text: Backup.running ? "Stop" : "Back Up Now"; onClicked: Backup.running ? Backup.stop() : Backup.start(true) } SButton { visible: Backup.set && pane.now.count > 0; enabled: pane.there; text: "Browse…"; primary: true; onClicked: Backup.browse("") } }
        }
        SToggle { visible: Backup.set; label: "Back up every hour"; sub: "Not while something is full screen"; key: "tmAuto" }
        SRow { visible: Backup.set && pane.now.count > 0; label: "Backups"; sub: "The oldest is from " + pane.when(pane.now.oldest ?? 0); Txt { text: String(pane.now.count ?? 0); color: Theme.text2 } }
        SRow { visible: Backup.set && (pane.now.missed?.length ?? 0) > 0 && pane.now.stage === "done"; label: "Could not be read"; sub: (pane.now.missed ?? []).slice(0, 3).map(m => m[0]).join(", "); Txt { text: String(pane.now.missed?.length ?? 0) + (pane.now.missed?.length === 20 ? "+" : ""); color: Theme.text2 } }
    }
    Group {
        title: Backup.set ? "Disk" : "Choose a Disk"
        footer: "The backup is a folder on the disk; nothing else there is touched. It is not encrypted: whoever has the disk can read your files."
        Repeater {
            model: Backup.disks.filter(d => !Backup.set || d.uuid === Prefs.tmDisk)
            SRow {
                id: dr
                required property var modelData
                label: modelData.name; icon: modelData.home ? "home" : modelData.removable ? "usb" : "hard_drive"; iconColor: "#8e8e93"
                sub: Backup.size(modelData.free) + " of " + Backup.size(modelData.size) + " free" + (modelData.home ? ". Your files are on it too: brings back what you delete or change, but is lost with them if the disk breaks" : modelData.same ? ". On the same drive as your files: no help if it breaks" : "") + (modelData.has ? ". Has " + modelData.has + (modelData.has === 1 ? " backup" : " backups") : "")
                SButton { text: Backup.set ? (pane.leave ? "Really Stop Using It" : "Stop Using") : "Use This Disk"; primary: !Backup.set || pane.leave; onClicked: { if (!Backup.set) Backup.choose(dr.modelData.uuid); else if (!pane.leave) pane.leave = true; else { pane.leave = false; if (Backup.running) Backup.stop(); Prefs.tmDisk = ""; } } }
            }
        }
        SRow { visible: Backup.set && !pane.there && Backup.looked; label: Prefs.tmName; sub: "Not connected"; icon: "hard_drive"; iconColor: "#8e8e93"; SButton { text: "Choose Another"; onClicked: Prefs.tmDisk = "" } }
        SRow { visible: !Backup.set && Backup.looked && Backup.disks.length === 0; label: "No other disk"; sub: "Connect a USB disk, or open an internal one in Files so that it is mounted." }
    }
    Group {
        visible: Backup.set
        title: "Leave Out"
        footer: "Always left out: caches, the Trash, installed Steam games, node_modules."
        Repeater { model: Prefs.tmSkip; SRow { id: sk; required property string modelData; label: modelData; icon: "folder_off"; iconColor: "#8e8e93"; SButton { text: "Remove"; onClicked: Prefs.tmSkip = Prefs.tmSkip.filter(x => x !== sk.modelData) } } }
        SPick { label: "Another folder"; current: "Add…"; options: dirs.list.filter(d => !Prefs.tmSkip.includes(d.n)).map(d => ({ value: d.n, label: d.n, sub: Backup.size(d.s) })); onOpened: if (!dirs.list.length) dirs.running = true; onPicked: v => Prefs.tmSkip = Prefs.tmSkip.concat([v]) }
        Process { id: dirs; property var list: []; command: ["sh", "-c", 'cd && nice -n 19 du -xb --max-depth=1 --exclude=./.cache . 2>/dev/null | sort -rn | head -60']; stdout: StdioCollector { onStreamFinished: dirs.list = text.split("\n").map(l => l.split("\t")).filter(l => l.length === 2 && l[1].startsWith("./")).map(l => ({ n: l[1].slice(2), s: Number(l[0]) })) } }
    }
}
