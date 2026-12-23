import QtQuick
Hover {
    id: b
    property string icon
    property int size: 19
    property real fill: 0
    property color ink: Theme.text
    implicitWidth: 30; implicitHeight: 28; radius: height / 2
    opacity: enabled ? 1 : 0.32
    Sym { anchors.centerIn: parent; text: b.icon; size: b.size; fill: b.fill; color: b.ink }
}
