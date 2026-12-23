import QtQuick
import Kit
Hover {
    id: r
    property string icon: ""
    property string text: ""
    property string note: ""
    property color tint: Theme.accent
    width: parent ? parent.width : 180; height: 30
    activeColor: Theme.accent
    readonly property color ink: active ? Theme.accentInk : Theme.text
    Sym { id: ic; visible: r.icon !== ""; x: 8; anchors.verticalCenter: parent.verticalCenter; text: r.icon; size: 18; fill: r.active ? 1 : 0; color: r.active ? Theme.accentInk : r.tint }
    Txt { x: r.icon ? 34 : 10; width: parent.width - x - (nt.visible ? nt.width + 14 : 8); anchors.verticalCenter: parent.verticalCenter; text: r.text; color: r.ink }
    Txt { id: nt; visible: r.note !== ""; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } text: r.note; font.pixelSize: 12; color: r.active ? Theme.accentInk : Theme.text3 }
}
