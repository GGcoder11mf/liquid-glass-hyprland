import QtQuick
// Modal panel that slides from the top of the window (macOS sheet). Put content inside; close() to dismiss.
Item {
    id: s
    property bool open: false
    property real w: 420
    property string title: ""
    property bool dismissable: true
    default property alias content: slot.data
    signal dismissed
    anchors.fill: parent
    visible: t > 0.001
    z: 1000
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    function close() { open = false; dismissed(); }
    onOpenChanged: if (open) forceActiveFocus()
    Keys.onEscapePressed: if (dismissable) close()
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, (Theme.dark ? 0.38 : 0.20) * s.t) }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: w => w.accepted = true; onClicked: if (s.dismissable) s.close() }
    Rectangle {
        id: panel
        width: Math.min(s.w, s.width - 40); height: Math.min(col.implicitHeight + 36, s.height - 40)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((s.height - height) * 0.36) - 24 * (1 - s.t)
        opacity: s.t; radius: 16; color: Theme.sheet
        border.width: 1; border.color: Theme.separator
        MouseArea { anchors.fill: parent; hoverEnabled: true }
        Column {
            id: col
            x: 18; y: 18; width: parent.width - 36; spacing: 12
            Txt { visible: s.title !== ""; text: s.title; font.pixelSize: Theme.lg; font.weight: Font.Bold; width: parent.width }
            Column { id: slot; width: parent.width; spacing: 10 }
        }
    }
}
