import QtQuick
import qs.services

// Rounded hover / press highlight with a pointer MouseArea. Put content inside.
Rectangle {
    id: root
    property bool enabled: true
    property bool active: false             // e.g. menu open / selected
    property color activeColor: Theme.fillPress
    property alias hovered: ma.containsMouse
    property alias pressed: ma.pressed
    property alias mouse: ma
    property int cursor: Qt.PointingHandCursor
    signal clicked(var mouse)
    signal rightClicked(var mouse)
    radius: Theme.radiusControl
    color: active ? activeColor : !enabled ? "transparent" : ma.pressed ? Theme.fillPress : ma.containsMouse ? Theme.fillHover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.cursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? root.rightClicked(m) : root.clicked(m)
    }
}
