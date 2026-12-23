import QtQuick
import Kit
// batch rename with live preview
Sheet {
    id: s
    required property var win
    property var list: []
    property string mode: "replace"
    title: "Rename " + list.length + " items"; w: 520
    function show(l) { list = l; a.text = ""; b.text = ""; open = true; a.input.forceActiveFocus(); }
    onDismissed: win.pane.focusView()
    readonly property var names: list.map((p, i) => {
        const n = p.split("/").pop(), dot = Fs.isDir(p) ? -1 : n.lastIndexOf("."), stem = dot > 0 ? n.slice(0, dot) : n, ext = dot > 0 ? n.slice(dot) : "";
        if (mode === "replace") { if (!a.text) return n; if (!rx.checked) return n.split(a.text).join(b.text); try { return n.replace(new RegExp(a.text, "g"), b.text); } catch (e) { return n; } }
        if (mode === "add") return a.text + stem + b.text + ext;
        if (mode === "case") return kase.value === "lower" ? n.toLowerCase() : kase.value === "upper" ? stem.toUpperCase() + ext : stem.toLowerCase().replace(/(^|[\s_\-(])(\S)/g, (m, x, y) => x + y.toUpperCase()) + ext;
        const num = String((parseInt(b.text) || 1) + i).padStart(String((parseInt(b.text) || 1) + list.length - 1).length, "0");
        return (a.text || "Item") + " " + num + ext;
    })
    function run() { const e = Ops.renameMany(list, names); if (e) err.text = e; else close(); }
    Segmented { value: s.mode; options: [{ value: "replace", label: "Replace Text" }, { value: "add", label: "Add Text" }, { value: "number", label: "Number" }, { value: "case", label: "Capitals" }]; onPicked: v => { s.mode = v; err.text = ""; } }
    Row { visible: s.mode !== "case"; spacing: 8; Field { id: a; width: 236; placeholder: s.mode === "replace" ? "Find" : s.mode === "add" ? "Before the name" : "Name"; onAccepted: s.run(); onEscaped: s.close(); onTextChanged: err.text = "" } Field { id: b; width: 236; placeholder: s.mode === "replace" ? "Replace with" : s.mode === "add" ? "After the name" : "Start at 1"; onAccepted: s.run(); onEscaped: s.close(); onTextChanged: err.text = "" } }
    Row { visible: s.mode === "replace"; spacing: 8; Toggle { id: rx; onToggled: v => checked = v } Txt { text: "Regular expression"; height: 18; font.pixelSize: 12 } }
    Segmented { id: kase; visible: s.mode === "case"; value: "title"; options: [{ value: "title", label: "Title Case" }, { value: "lower", label: "lowercase" }, { value: "upper", label: "UPPERCASE" }]; onPicked: v => value = v }
    Rectangle {
        width: parent.width; height: Math.min(220, s.list.length * 22 + 10); radius: 8; color: Theme.fill; clip: true
        ListView { id: l; anchors { fill: parent; margins: 5 } model: s.list; boundsBehavior: Flickable.StopAtBounds; delegate: Item { required property string modelData; required property int index; width: l.width; height: 22; readonly property string old: modelData.split("/").pop(); Txt { x: 6; width: parent.width / 2 - 22; height: 22; text: parent.old; color: Theme.text2; font.pixelSize: 12; elide: Text.ElideMiddle } Sym { x: parent.width / 2 - 12; y: 3; size: 14; text: "arrow_forward"; color: Theme.text3 } Txt { x: parent.width / 2 + 10; width: parent.width / 2 - 16; height: 22; text: s.names[parent.index] ?? ""; font.pixelSize: 12; elide: Text.ElideMiddle; color: s.names[parent.index] !== parent.old ? Theme.accent : Theme.text2 } } }
    }
    Txt { id: err; visible: text !== ""; color: Theme.red; width: parent.width; wrapMode: Text.Wrap }
    Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: s.close() } Btn { text: "Rename"; primary: true; onClicked: s.run() } }
}
