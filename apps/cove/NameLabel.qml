import QtQuick
import Kit
// file name, turning into an editor while renaming
Item {
    id: n
    property string name
    property bool isDir
    property bool center: false
    property bool sel: false
    property bool on: true
    property bool editing: false
    property int lines: 1
    property var tags: []
    property bool dim: false
    readonly property string shown: (!isDir && !cfgExt && /^.+\.[^. ]{1,6}$/.test(name)) ? name.replace(/\.[^.]+$/, "") : name
    property bool cfgExt: true
    signal rename(string to)
    signal cancel
    implicitHeight: lab.implicitHeight + (center ? 4 : 0)
    readonly property var colors: ({ Red: Theme.red, Orange: Theme.orange, Yellow: Theme.yellow, Green: Theme.green, Blue: Theme.accents.blue, Purple: Theme.accents.purple, Grey: Theme.accents.graphite })
    Rectangle {
        visible: n.center && n.sel && !n.editing
        width: Math.min(parent.width, lab.contentWidth + dots.width + 12); height: lab.contentHeight + 4
        anchors.horizontalCenter: parent.horizontalCenter; y: 0; radius: 5
        color: n.on ? Theme.accent : Theme.fillPress
    }
    Row {
        id: dots
        visible: n.tags.length > 0 && !n.editing; spacing: -4
        x: n.center ? (parent.width - lab.contentWidth - width) / 2 - 1 : Math.min(lab.contentWidth + 6, parent.width - width)
        y: n.center ? 5 : (parent.height - height) / 2
        Repeater { model: n.tags.slice(0, 3); Rectangle { required property string modelData; width: 9; height: 9; radius: 5; color: n.colors[modelData] ?? Theme.text3; border.width: 1; border.color: Theme.dark ? "#66000000" : "#ccffffff" } }
    }
    Txt {
        id: lab
        visible: !n.editing
        x: n.center && dots.visible ? dots.width / 2 + 1 : 0
        y: n.center ? 2 : 0
        width: parent.width - (dots.visible && !n.center ? dots.width + 6 : n.center ? 6 : 0)
        height: n.center ? implicitHeight : parent.height
        anchors.horizontalCenter: n.center && !dots.visible ? parent.horizontalCenter : undefined
        text: n.shown
        font.pixelSize: n.center ? 12 : 13
        horizontalAlignment: n.center ? Text.AlignHCenter : Text.AlignLeft
        wrapMode: n.lines > 1 ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
        maximumLineCount: n.lines
        elide: n.lines > 1 ? Text.ElideRight : Text.ElideMiddle
        lineHeight: n.center ? 0.95 : 1
        color: n.sel && n.on ? Theme.accentInk : Theme.text
        opacity: n.dim ? 0.5 : 1
    }
    Loader {
        active: n.editing
        anchors { left: parent.left; right: parent.right; verticalCenter: n.center ? undefined : parent.verticalCenter }
        y: 0; z: 10
        sourceComponent: Rectangle {
            height: 22; radius: 5
            color: Theme.dark ? "#1c1c1e" : "white"; border.width: 2; border.color: Theme.accent
            TextInput {
                id: ti
                property bool done: false
                anchors { fill: parent; leftMargin: 5; rightMargin: 5 }
                text: n.name; clip: true; selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: n.center && contentWidth < width ? TextInput.AlignHCenter : TextInput.AlignLeft
                font.family: Theme.font; font.pixelSize: n.center ? 12 : 13; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
                Component.onCompleted: { forceActiveFocus(); const i = n.isDir ? -1 : n.name.lastIndexOf("."); i > 0 ? select(0, i) : selectAll(); }
                function commit() { if (done) return; done = true; n.rename(text); }
                onAccepted: commit()
                onActiveFocusChanged: if (!activeFocus) commit()
                Keys.onEscapePressed: { done = true; n.cancel(); }
            }
        }
    }
}
