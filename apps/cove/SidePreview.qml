import QtQuick
import Kit
// The panel beside the files: what is selected, shown and described. Nothing selected: the folder itself.
Item {
    id: s
    required property var win
    readonly property var pane: win.pane
    readonly property var sel: pane ? pane.sel : []
    readonly property string want: sel.length === 1 ? sel[0] : sel.length === 0 && pane && !pane.virt ? pane.loc : ""
    property string path: want
    property real bytes: -1
    // running through a folder with the arrow keys shouldn't open every file on the way
    onWantChanged: wait.restart()
    Timer { id: wait; interval: 90; onTriggered: s.path = s.want }
    Connections { target: s.win; function onLooked() { s.path = ""; wait.restart(); } }
    onSelChanged: { bytes = -1; if (sel.length > 1) add.restart(); }
    Timer { id: add; interval: 200; onTriggered: { const l = s.sel; if (l.length > 1) Fs.folderSize(l, b => { if (s.sel === l || s.sel.length === l.length) s.bytes = b; }); } }

    Preview {
        visible: s.sel.length < 2 && s.path !== ""
        anchors { fill: parent; margins: 14; bottomMargin: btns.visible ? 58 : 14 }
        path: s.sel.length < 2 ? s.path : ""
        details: true
    }
    // several files: a small fanned pile
    Item {
        visible: s.sel.length > 1
        anchors { fill: parent; margins: 14; bottomMargin: 58 }
        Repeater {
            model: s.sel.length > 1 ? s.sel.slice(0, 3).reverse() : []
            FileIcon {
                required property string modelData
                required property int index
                readonly property int k: Math.min(3, s.sel.length) - 1 - index
                readonly property var st: Fs.stat(modelData)
                width: Math.min(150, parent.width * 0.6); height: width
                x: (parent.width - width) / 2 + k * 16 - 14; y: parent.height * 0.28 - width / 2 - k * 10
                rotation: [-4, 5, 12][k]
                icon: st.icon ?? ""; look: st.look ?? ""; thumb: st.isDir ? "" : st.thumb ?? ""; px: 256
            }
        }
        Column {
            y: parent.height * 0.28 + 110; width: parent.width; spacing: 3
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: s.sel.length + " items"; font.pixelSize: 16; font.weight: Font.Bold }
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.text2; font.pixelSize: 12; text: s.bytes < 0 ? "Adding up…" : Os.bytes(s.bytes) }
        }
    }
    Txt { visible: s.path === "" && s.sel.length < 2; anchors.centerIn: parent; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.text2; text: "Select a file to see it here." }
    Row {
        id: btns
        visible: s.sel.length > 0
        anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter } spacing: 8
        Btn { text: "Open"; primary: true; onClicked: s.pane.openSelected() }
        Btn { visible: s.sel.length === 1; text: "Quick Look"; onClicked: s.win.quickLook() }
        IconBtn { icon: "more_horiz"; tip: "More"; onClicked: s.pane.contextMenu(s.pane.dir.current) }
    }
}
