import QtQuick
// traffic lights
Row {
    id: r
    property var win
    spacing: 8
    readonly property bool hot: hh.hovered
    HoverHandler { id: hh }
    component L: Rectangle {
        id: l
        property color c
        property string s
        signal hit
        width: 12; height: 12; radius: 6
        color: r.win.active || r.hot ? (ma.pressed ? Qt.darker(c, 1.25) : c) : Theme.dark ? "#58585c" : "#cfcfd3"
        Sym { anchors.centerIn: parent; visible: r.hot; text: l.s; size: 10; weight: 700; color: Qt.rgba(0, 0, 0, 0.6) }
        MouseArea { id: ma; anchors.fill: parent; anchors.margins: -3; onClicked: l.hit() }
    }
    L { c: "#ff5f57"; s: "close"; onHit: r.win.close() }
    L { c: "#febc2e"; s: "remove"; onHit: Os.minimize() }
    L { c: "#28c840"; s: "add"; onHit: Os.zoom() }
}
