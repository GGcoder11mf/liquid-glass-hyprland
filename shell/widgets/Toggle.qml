import QtQuick
import qs.services

// macOS switch: 32x18 capsule, accent when on, white knob with a soft shadow.
Item {
    id: root
    property bool checked: false
    signal toggled(bool value)
    implicitWidth: 32
    implicitHeight: 18

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14))
        Behavior on color { ColorAnimation { duration: Theme.med } }
    }
    Rectangle {
        id: knob
        readonly property real inset: 2
        height: root.height - 2 * inset
        width: height + (press.pressed ? 5 : 0)      // the knob stretches under the finger
        radius: height / 2
        y: inset
        x: root.checked ? root.width - width - inset : inset
        color: "white"
        border.width: Theme.dark ? 0 : 0.5
        border.color: Qt.rgba(0, 0, 0, 0.08)
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 320; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
    }
    MouseArea {
        id: press
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
