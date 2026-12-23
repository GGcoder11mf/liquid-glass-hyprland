import QtQuick
// two dots, centred on the digits
Item {
    id: c
    property real d: 30
    property real h: 160
    property color ink: "white"
    property real inset: 0
    property bool square: false
    property real spread: 0.22
    implicitWidth: d; implicitHeight: h
    Repeater { model: 2; Rectangle { required property int index; width: c.d - 2 * c.inset; height: width; radius: c.square ? 0 : width / 2; x: c.inset; color: c.ink; antialiasing: true; y: c.inset + c.h / 2 - c.d / 2 + (index ? 1 : -1) * Math.max(c.d * 0.95, Math.min(c.h * c.spread, c.d * 3.2)) } }
}
