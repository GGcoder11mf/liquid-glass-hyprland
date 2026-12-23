import QtQuick
import Kit
Sheet {
    id: s
    required property var win
    property var files: []
    property string mime
    property var apps: []
    property string pick: ""
    title: "Open with"; w: 400
    readonly property var shown: apps.filter(a => a.name.toLowerCase().includes(q.text.toLowerCase()))
    function show(l, m) { files = l; mime = m; pick = ""; q.text = ""; always.checked = false; open = true; q.input.forceActiveFocus(); Fs.allApps(r => apps = r); }
    function run() { const id = pick || shown[0]?.id; if (!id) return; if (always.checked) Fs.setDefaultApp(mime, id); Fs.openWith(id, files); close(); }
    onDismissed: win.pane.focusView()
    Field { id: q; width: parent.width; icon: "search"; placeholder: "Find an app"; onAccepted: s.run(); onEscaped: s.close() }
    Rectangle {
        width: parent.width; height: 270; radius: 8; color: Theme.fill; clip: true
        ListView { id: l; anchors { fill: parent; margins: 5 } model: s.shown; boundsBehavior: Flickable.StopAtBounds; clip: true; delegate: Rectangle { id: r; required property var modelData; width: l.width; height: 32; radius: 6; readonly property bool on: s.pick === modelData.id; color: on ? Theme.accent : "transparent"; Image { x: 7; y: 5; width: 22; height: 22; source: r.modelData.icon ? "image://icon/" + encodeURIComponent(r.modelData.icon) : ""; sourceSize: Qt.size(48, 48); mipmap: true } Txt { x: 38; width: parent.width - 46; height: 32; text: r.modelData.name; color: r.on ? Theme.accentInk : Theme.text } MouseArea { anchors.fill: parent; onClicked: s.pick = r.modelData.id; onDoubleClicked: { s.pick = r.modelData.id; s.run(); } } } }
        Scroll { view: l }
    }
    Row { spacing: 8; Toggle { id: always; onToggled: v => checked = v } Txt { height: 18; font.pixelSize: 12; text: "Always open this kind of file with it" } }
    Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: s.close() } Btn { text: "Open"; primary: true; onClicked: s.run() } }
}
