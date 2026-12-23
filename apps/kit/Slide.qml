import QtQuick
Item {
    id: s
    property real from: 0
    property real to: 1
    property real value: 0
    signal moved(real v)
    implicitWidth: 120; implicitHeight: 20
    readonly property real f: Math.max(0, Math.min(1, (value - from) / (to - from)))
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Theme.fillPress; Rectangle { width: parent.width * s.f; height: 4; radius: 2; color: Theme.accent } }
    Rectangle { width: 14; height: 14; radius: 7; anchors.verticalCenter: parent.verticalCenter; x: (s.width - 14) * s.f; color: "white"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.12) }
    MouseArea { anchors.fill: parent; function go(x) { s.moved(s.from + (s.to - s.from) * Math.max(0, Math.min(1, (x - 7) / (s.width - 14)))); } onPressed: m => go(m.x); onPositionChanged: m => go(m.x) }
}
