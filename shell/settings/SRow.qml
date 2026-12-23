import QtQuick
import Quickshell.Widgets
import qs.services
import qs.widgets

// One row: optional coloured icon, label + subtitle on the left, a control on the right.
Item {
    id: r
    property string label: ""
    property string sub: ""
    property string icon: ""
    property color iconColor: Theme.accent
    property string image: ""
    property bool line: y > 0                // the separator above
    default property alias trailing: tr.data
    width: parent ? parent.width : 0
    implicitHeight: Math.max(sub !== "" ? 50 : 38, tr.childrenRect.height + 14)
    opacity: enabled ? 1 : 0.45

    Rectangle {
        visible: r.line
        x: 10; width: parent.width - 20; height: 1
        color: Theme.separator
    }
    Row {
        id: lead
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Rectangle {
            visible: r.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 24; height: 24; radius: 6
            color: r.iconColor
            Sym { anchors.centerIn: parent; text: r.icon; size: 16; fill: 1; color: "white" }
        }
        IconImage {
            visible: r.image !== ""
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 24
            source: r.image
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: r.width - lead.x - tr.width - 40 - (r.icon !== "" || r.image !== "" ? 34 : 0)
            Txt { width: parent.width; text: r.label }
            Txt { width: parent.width; visible: r.sub !== ""; text: r.sub; color: Theme.text2; font.pixelSize: Theme.textSm; wrapMode: Text.Wrap; maximumLineCount: 2 }
        }
    }
    Item {
        id: tr
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
