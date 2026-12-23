import QtQuick
import qs.services
import qs.widgets

// A titled, rounded box of rows (System Settings "inset grouped" list).
Column {
    id: g
    property string title: ""
    property string footer: ""
    default property alias content: box.data
    width: parent ? parent.width : 0
    spacing: 6
    Txt {
        visible: g.title !== ""
        leftPadding: 10; topPadding: 12; bottomPadding: 3
        text: g.title
        font.weight: Font.DemiBold
    }
    Rectangle {
        width: g.width
        height: box.implicitHeight
        radius: 12
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(1, 1, 1, 0.72)
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)
        Column { id: box; width: parent.width }
    }
    Txt {
        visible: g.footer !== ""
        width: g.width
        leftPadding: 10
        text: g.footer
        wrapMode: Text.Wrap
        color: Theme.text2
        font.pixelSize: Theme.textSm
    }
}
