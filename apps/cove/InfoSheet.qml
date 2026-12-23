import QtQuick
import Kit
Sheet {
    id: s
    required property var win
    property var list: []
    property var st: ({})
    property var facts: []
    property string sum: ""
    property string sumOf: ""
    property real bytes: -1
    property string inside: ""
    readonly property bool one: list.length === 1
    w: 460
    function show(l) {
        list = l; st = Fs.stat(l[0]); facts = []; sum = ""; sumOf = ""; bytes = -1; inside = ""; open = true;
        Fs.folderSize(l, (b, f, d) => { if (list !== l) return; bytes = b; if (d > 0) inside = f.toLocaleString(Qt.locale(), "f", 0) + " files in " + d.toLocaleString(Qt.locale(), "f", 0) + " folders"; });
        if (one && !st.isDir) Fs.media(l[0], st.kind, r => { if (list === l) facts = r; });
    }
    onDismissed: win.pane.focusView()
    Row {
        spacing: 14; width: parent.width
        FileIcon { width: 64; height: 64; icon: s.one ? s.st.icon ?? "" : "folder-documents"; look: s.one ? s.st.look ?? "" : ""; thumb: s.one ? s.st.thumb ?? "" : "" }
        Column { width: parent.width - 78; anchors.verticalCenter: parent.verticalCenter; spacing: 3; Txt { width: parent.width; font.pixelSize: 16; font.weight: Font.Bold; wrapMode: Text.WrapAnywhere; maximumLineCount: 2; text: s.one ? s.st.name ?? "" : s.list.length + " items" } Txt { color: Theme.text2; text: s.bytes < 0 ? "Adding up…" : Os.bytes(s.bytes) + (s.inside ? " · " + s.inside : "") } }
    }
    component Line: Item { property string k; property string v; property bool copy: false; width: parent.width; height: v ? Math.max(23, lv.implicitHeight + 6) : 0; visible: v !== ""; Txt { text: parent.k; color: Theme.text2; font.pixelSize: 12; y: 4 } TextEdit { id: lv; readOnly: true; selectByMouse: true; x: 120; y: 4; width: parent.width - 120; text: parent.v; font.family: Theme.font; font.pixelSize: 12; color: Theme.text; selectionColor: Theme.accent; wrapMode: TextEdit.WrapAnywhere } }
    Column {
        width: parent.width; visible: s.one
        Line { k: "Kind"; v: s.st.comment ?? "" }
        Line { k: "Where"; v: s.one ? (s.list[0].replace(/\/[^/]*$/, "") || "/") : "" }
        Line { k: "Link to"; v: s.st.target ?? "" }
        Repeater { model: s.facts; Line { required property var modelData; k: modelData.k; v: modelData.v } }
        Line { k: "Created"; v: s.st.btime ? s.st.btime.toLocaleString(Qt.locale(), "d MMMM yyyy, h:mm:ss AP") : "" }
        Line { k: "Modified"; v: s.st.mtime ? s.st.mtime.toLocaleString(Qt.locale(), "d MMMM yyyy, h:mm:ss AP") : "" }
        Line { k: "Owner"; v: s.st.owner ? s.st.owner + " · " + s.st.group : "" }
        Line { k: s.sumOf.toUpperCase(); v: s.sum }
    }
    Txt { visible: s.one && !!s.st.mine; text: "Permissions"; font.weight: Font.DemiBold }
    Column {
        visible: s.one && !!s.st.mine; width: parent.width; spacing: 6
        Repeater {
            model: [["You", 6], ["Group", 3], ["Others", 0]]
            Item {
                id: r
                required property var modelData
                width: parent.width; height: 26
                readonly property int bits: ((s.st.mode ?? 0) >> modelData[1]) & 7
                Txt { text: r.modelData[0]; height: 26 }
                Segmented { anchors.right: parent.right; height: 26; value: r.bits & 6; options: [{ value: 0, label: "Nothing" }, { value: 4, label: "Read" }, { value: 6, label: "Read & Write" }]; onPicked: v => { let b = v | (s.st.isDir ? (v ? 1 : 0) : r.bits & 1); s.mode((s.st.mode & ~(7 << r.modelData[1])) | (b << r.modelData[1])); } }
            }
        }
        Item { visible: !s.st.isDir; width: parent.width; height: 22; Txt { text: "Can be run as a program"; height: 22 } Toggle { anchors.right: parent.right; y: 2; checked: !!(s.st.mode & 0o100); onToggled: v => s.mode(v ? s.st.mode | 0o111 : s.st.mode & ~0o111) } }
    }
    function mode(m) { const e = Fs.chmod(list, m, false); if (e) win.say(e); st = Fs.stat(list[0]); }
    Row {
        width: parent.width; spacing: 8
        Btn { visible: s.one && !s.st.isDir; text: "SHA-256"; onClicked: { s.sumOf = "sha256"; s.sum = "Working…"; Fs.checksum(s.list[0], "sha256", h => s.sum = h || "Couldn’t read the file"); } }
        Btn { visible: s.one && !s.st.isDir; text: "MD5"; onClicked: { s.sumOf = "md5"; s.sum = "Working…"; Fs.checksum(s.list[0], "md5", h => s.sum = h || "Couldn’t read the file"); } }
        Btn { visible: s.one && !!s.st.isDir && !!s.st.mine; text: "Apply Permissions to Contents"; onClicked: { const l = s.list, m = s.st.mode; s.close(); s.win.ask("Change everything inside “" + s.st.name + "”?", "Apply", () => { const e = Fs.chmod(l, m, true); s.win.say(e || "Permissions applied."); }, "Files keep not being executable."); } }
        Btn { text: "Done"; primary: true; onClicked: s.close() }
    }
}
