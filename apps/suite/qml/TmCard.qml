import QtQuick
import Kit
import "."
// One folder at one time. items: backup.py's lines [name, kind, size, mtime, mode, content]
Item {
    id: c
    property var win
    property var items: null                 // null: not read yet
    property bool gone: false                // the folder was not there then
    property bool past: true
    property bool front: false
    readonly property var shown: (items ?? []).filter(e => win.hidden || !e[0].startsWith(".")).sort((a, b) => (b[1] === "d") - (a[1] === "d") || a[0].localeCompare(b[0], undefined, { numeric: true, sensitivity: "base" }))
    readonly property int cols: Math.max(1, Math.floor(g.width / 118))
    function reveal(n: string): void { const i = shown.findIndex(e => e[0] === n); if (i >= 0) g.positionViewAtIndex(i, GridView.Contain); }
    GridView {
        id: g
        anchors.fill: parent; anchors.margins: 12; anchors.topMargin: 6; clip: true
        cellWidth: width / c.cols; cellHeight: 112; boundsBehavior: Flickable.StopAtBounds; interactive: c.front
        model: c.shown
        delegate: Item {
            id: it
            required property var modelData
            readonly property string name: modelData[0]
            readonly property bool sel: c.front && c.win.pick.includes(name)
            readonly property int state_: c.past ? c.win.compare(modelData) : 0          // 1: not there today, 2: different today
            width: g.cellWidth; height: g.cellHeight
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 4; width: 70; height: 66; radius: 12; color: it.sel ? Theme.fillPress : ma.containsMouse && c.front ? Theme.fill : "transparent" }
            Image {
                id: pic
                readonly property bool photo: c.past && it.modelData[1] === "f" && it.modelData[2] < 3e7 && /\.(jpe?g|png|webp|gif|bmp|svg|avif)$/i.test(it.name)
                property bool bad: false
                anchors.horizontalCenter: parent.horizontalCenter; y: 9; width: 56; height: 56; sourceSize: photo && !bad ? Qt.size(160, 160) : Qt.size(56 * Screen.devicePixelRatio, 56 * Screen.devicePixelRatio); asynchronous: true; fillMode: Image.PreserveAspectFit; mipmap: true
                source: photo && !bad ? c.win.object(it.modelData[5]) : it.modelData[1] === "d" ? "image://icon/folder" : "image://icon/file:" + encodeURIComponent(it.name)
                onStatusChanged: if (status === Image.Error && photo) bad = true
                opacity: status === Image.Ready ? (it.name.startsWith(".") ? 0.6 : 1) : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Rectangle { visible: it.state_ > 0; x: parent.width / 2 + 16; y: 6; width: 18; height: 18; radius: 9; color: it.state_ === 1 ? Theme.green : Theme.orange; Sym { anchors.centerIn: parent; size: 13; fill: 1; color: "white"; text: it.state_ === 1 ? "add" : "edit" } }
            Rectangle { visible: it.sel; anchors.centerIn: nm; width: Math.min(nm.width, nm.contentWidth) + 12; height: nm.contentHeight + 4; radius: 6; color: Theme.accent }
            Txt { id: nm; anchors.horizontalCenter: parent.horizontalCenter; y: 74; width: parent.width - 14; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignTop; text: it.name.replace(/\n/g, " "); font.pixelSize: 12; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 2; elide: Text.ElideRight; color: it.sel ? Theme.accentInk : Theme.text }
            MouseArea { id: ma; anchors.fill: parent; anchors.margins: 3; hoverEnabled: true; enabled: c.front; onClicked: m => c.win.choose(it.name, !!(m.modifiers & Qt.ControlModifier)); onDoubleClicked: c.win.enter(it.modelData) }
            Tip { visible: ma.containsMouse && it.state_ > 0; text: it.state_ === 1 ? "Not there today" : "Different today" }
        }
        MouseArea { anchors.fill: parent; z: -1; enabled: c.front; onClicked: c.win.pick = [] }
    }
    ScrollBar { visible: c.front; flick: g }
    Column {
        visible: c.gone || c.items !== null && c.shown.length === 0
        anchors.centerIn: parent; spacing: 8; width: 320
        Sym { anchors.horizontalCenter: parent.horizontalCenter; text: c.gone ? "folder_off" : "folder_open"; size: 44; color: Theme.text3 }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.text2; text: c.gone ? (c.past ? "This folder was not there yet." : "This folder is not there any more.\nGo back in time to find it.") : "This folder was empty." }
    }
}
