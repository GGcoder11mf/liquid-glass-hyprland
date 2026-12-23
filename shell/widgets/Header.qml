import QtQuick
import qs.services

// Popover section header: bold title on the left, optional switch on the right.
Item {
    id: root
    property string title
    property bool toggle: false
    property bool checked: false
    property bool small: false
    signal toggled(bool v)
    width: parent?.width ?? 200
    height: small ? 26 : 34
    Txt {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        font.pixelSize: root.small ? Theme.textSm : Theme.textMd
        font.weight: root.small ? Font.DemiBold : Font.Bold
        color: root.small ? Theme.text2 : Theme.text
    }
    Toggle {
        visible: root.toggle
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        onToggled: v => root.toggled(v)
    }
}
