import QtQuick
Item {
    id: root
    property bool checked: false
    signal toggled(bool value)
    implicitWidth: 32; implicitHeight: 18
    Rectangle { anchors.fill: parent; radius: 9; color: root.checked ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14); Behavior on color { ColorAnimation { duration: Theme.med } } }
    Rectangle { width: 14; height: 14; radius: 7; y: 2; x: root.checked ? 16 : 2; color: "white"; Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
    MouseArea { anchors.fill: parent; onClicked: root.toggled(!root.checked) }
}
