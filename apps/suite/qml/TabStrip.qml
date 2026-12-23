import QtQuick
import Kit
Item {
    id: s
    property var tabs: []                 // [{ name, modified, tip }]
    property int current: 0
    signal picked(int i)
    signal closing(int i)
    signal menuFor(int i)
    readonly property real tw: tabs.length ? Math.min(210, width / tabs.length) : 0
    clip: true
    Repeater {
        model: s.tabs.length
        Hover {
            id: t
            required property int index
            readonly property var d: s.tabs[index] ?? ({})
            readonly property bool on: index === s.current
            x: index * s.tw; width: s.tw - 4; height: s.height; radius: 8
            active: on; activeColor: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.85)
            tip: d.tip ?? ""
            Txt { anchors { fill: parent; leftMargin: 26; rightMargin: 22 } text: t.d.name ?? ""; horizontalAlignment: Text.AlignHCenter; font.weight: t.on ? Font.Medium : Font.Normal; color: t.on ? Theme.text : Theme.text2 }
            onClicked: s.picked(index)
            onMiddleClicked: s.closing(index)
            onRightClicked: s.menuFor(index)
            Rectangle { visible: !!t.d.modified && !cb.visible; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: Theme.text2 }
            IconBtn { id: cb; visible: t.hovered || hovered; x: 4; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 6; icon: "close"; size: 14; onClicked: s.closing(t.index) }
        }
    }
}
