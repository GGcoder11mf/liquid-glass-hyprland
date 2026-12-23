import QtQuick
import Kit
// running copies, moves, archives… with pause, cancel and conflict questions
Column {
    id: j
    required property var win
    spacing: 8
    function remain(s) { return s < 0 || !isFinite(s) ? "" : s < 60 ? Math.max(1, Math.round(s)) + " s left" : s < 3600 ? Math.round(s / 60) + " min left" : (s / 3600).toFixed(1) + " h left"; }
    Repeater {
        model: Ops.jobs
        Rectangle {
            id: c
            required property var modelData
            readonly property var k: modelData
            property bool grown: false
            Timer { interval: 350; running: true; onTriggered: c.grown = true }     // quick jobs never flash a card
            visible: grown && (k.state !== "done" || linger.running) || k.state === "conflict" || k.state === "failed"
            // longer jobs also show in the desktop's island
            property bool told: false
            readonly property string jid: "cove" + String(k).replace(/[^0-9a-fx]/gi, "")
            Timer { interval: 1500; repeat: true; triggeredOnStart: false; running: c.k.state === "running"; onTriggered: { interval = 1000; c.told = true; Os.shell(["shell", "progress", c.jid, c.k.icon, c.k.title, String(c.k.total > 0 ? Math.min(0.999, c.k.done / c.k.total) : -1), remain(c.k.eta) || c.k.detail]); } }
            readonly property string st: k.state
            onStChanged: if (told && (st === "done" || st === "failed" || st === "cancelled")) { told = false; Os.shell(st === "done" ? ["shell", "progress", jid, k.icon, k.title, "1", ""] : ["shell", "endprogress", jid]); }
            Timer { id: linger; interval: 900; running: c.k.state === "done" && c.grown }
            width: 330; height: col.implicitHeight + 22; radius: 14; color: Theme.sheet; border.width: 1; border.color: Theme.separator
            readonly property bool measured: k.total > 0
            Column {
                id: col
                x: 13; y: 11; width: parent.width - 26; spacing: 6
                Item {
                    width: parent.width; height: 22
                    Sym { id: ic; text: c.k.state === "failed" ? "error" : c.k.state === "done" ? "check_circle" : c.k.icon; size: 18; color: c.k.state === "failed" ? Theme.red : c.k.state === "done" ? Theme.green : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                    Txt { x: 26; width: parent.width - 84; anchors.verticalCenter: parent.verticalCenter; text: c.k.title; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        IconBtn { visible: c.k.state === "running" || c.k.state === "paused"; implicitWidth: 24; implicitHeight: 22; size: 17; icon: c.k.state === "paused" ? "play_arrow" : "pause"; onClicked: c.k.state === "paused" ? c.k.resume() : c.k.pause() }
                        IconBtn { implicitWidth: 24; implicitHeight: 22; size: 17; icon: "close"; onClicked: c.k.state === "running" || c.k.state === "paused" || c.k.state === "conflict" ? c.k.cancel() : Ops.dismiss(c.k) }
                    }
                }
                Rectangle {
                    visible: c.k.state === "running" || c.k.state === "paused"
                    width: parent.width; height: 5; radius: 3; color: Theme.fillPress; clip: true
                    Rectangle { visible: c.measured; height: 5; radius: 3; color: c.k.state === "paused" ? Theme.text3 : Theme.accent; width: parent.width * Math.min(1, c.k.done / Math.max(1, c.k.total)); Behavior on width { NumberAnimation { duration: 200 } } }
                    Rectangle { visible: !c.measured; width: 90; height: 5; radius: 3; color: Theme.accent; NumberAnimation on x { running: !c.measured && c.visible; from: -90; to: 310; duration: 1100; loops: Animation.Infinite } }
                }
                Txt { visible: text !== "" && c.k.state !== "conflict"; width: parent.width; font.pixelSize: 11; color: Theme.text2; wrapMode: c.k.state === "failed" ? Text.Wrap : Text.NoWrap; elide: c.k.state === "failed" ? Text.ElideNone : Text.ElideMiddle; text: c.k.state === "failed" ? c.k.errors.slice(0, 3).join("\n").replace(/^PASSWORD:.*/, "This archive needs a password.") : c.k.state === "done" ? "Done" : (c.measured ? Os.bytes(c.k.done) + " of " + Os.bytes(c.k.total) + (c.k.speed > 0 ? " · " + Os.bytes(c.k.speed) + "/s · " + j.remain(c.k.eta) : "") : c.k.detail) }
                Column {
                    visible: c.k.state === "conflict"; width: parent.width; spacing: 8
                    readonly property var q: c.k.conflict
                    Txt { width: parent.width; wrapMode: Text.Wrap; text: "“" + (parent.q.name ?? "") + "” is already in “" + ((parent.q.dir ?? "").split("/").pop() || "/") + "”."; font.pixelSize: 12 }
                    Txt { visible: !parent.q.dirs; width: parent.width; font.pixelSize: 11; color: Theme.text2; wrapMode: Text.Wrap; text: parent.q.srcTime ? "New: " + Os.bytes(parent.q.srcSize) + ", " + parent.q.srcTime.toLocaleString(Qt.locale(), Locale.ShortFormat) + "\nExisting: " + Os.bytes(parent.q.dstSize) + ", " + parent.q.dstTime.toLocaleString(Qt.locale(), Locale.ShortFormat) : "" }
                    Flow { width: parent.width; spacing: 6; Btn { visible: !!parent.parent.q.dirs; text: "Merge"; primary: true; onClicked: c.k.resolve("merge", all.checked) } Btn { text: "Keep Both"; primary: !parent.parent.q.dirs; onClicked: c.k.resolve("both", all.checked) } Btn { text: "Replace"; onClicked: c.k.resolve("replace", all.checked) } Btn { text: "Skip"; onClicked: c.k.resolve("skip", all.checked) } }
                    Row { spacing: 8; Toggle { id: all; onToggled: v => checked = v } Txt { text: "Do this for all"; font.pixelSize: 12; height: 18 } }
                    Txt { width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 11; color: Theme.text3; text: "Replaced files go to the Trash." }
                }
            }
        }
    }
}
