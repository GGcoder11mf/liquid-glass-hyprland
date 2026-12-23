import QtQuick
// Toolbar buttons that belong together share one capsule of glass
Item {
    id: g
    default property alias content: row.data
    implicitWidth: row.implicitWidth + 6; implicitHeight: 32
    ControlGlass { knobR_: Qt.rect(0, 0, g.width, g.height); color: Theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.42); at: Qt.point(hh.point.position.x, hh.point.position.y); glow: hh.hovered ? 0.5 : 0; Behavior on glow { NumberAnimation { duration: Theme.med } } }
    HoverHandler { id: hh }
    Row { id: row; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 1 }
}
