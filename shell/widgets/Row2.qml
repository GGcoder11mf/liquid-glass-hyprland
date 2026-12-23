import QtQuick
import qs.services

// List row used in status menus: round icon (accent when active) · title/subtitle · trailing text/check.
Hover {
    id: root
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool check: false
    property string trailing: ""
    width: parent?.width ?? 200
    height: subtitle ? 40 : 34
    radius: 8

    Rectangle {
        id: circle
        x: 6
        anchors.verticalCenter: parent.verticalCenter
        width: 26; height: 26; radius: 13
        visible: root.icon !== ""
        color: root.active ? Theme.accent : Theme.fill
        Sym {
            anchors.centerIn: parent
            text: root.icon
            size: 16
            fill: 1
            color: root.active ? Theme.accentInk : Theme.text
        }
    }
    Column {
        anchors.left: circle.visible ? circle.right : parent.left
        anchors.leftMargin: circle.visible ? 10 : 10
        anchors.right: tail.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Txt { width: parent.width; text: root.title; font.weight: Font.Medium }
        Txt { visible: root.subtitle !== ""; width: parent.width; text: root.subtitle; color: Theme.text2; font.pixelSize: Theme.textSm }
    }
    Item {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: 10
        width: Math.max(chk.visible ? 16 : 0, tailTxt.visible ? tailTxt.implicitWidth : 0)
        height: parent.height
        Sym { id: chk; visible: root.check; anchors.centerIn: parent; text: "check"; size: 16; weight: 600 }
        Txt { id: tailTxt; visible: root.trailing !== ""; anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; text: root.trailing; color: Theme.text2; font.pixelSize: Theme.textSm }
    }
}
