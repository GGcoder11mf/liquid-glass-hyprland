import QtQuick
import qs.services
import qs.widgets

// A row that opens into a searchable list: for choices too long for a pop-up. options: [{ value, label, sub }]
Column {
    id: t
    property alias label: head.label
    property alias sub: head.sub
    property alias icon: head.icon
    property alias iconColor: head.iconColor
    property string current: ""              // text shown on the button
    property var value
    property var options: []
    property bool open: false
    signal picked(var value)
    signal opened()
    width: parent ? parent.width : 0
    SRow { id: head; SButton { text: t.open ? "Done" : (t.current || "Choose…"); onClicked: { t.open = !t.open; if (t.open) t.opened(); } } }
    Item {
        width: parent.width; clip: true
        height: t.open ? 236 : 0
        visible: height > 0
        Behavior on height { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 320; easing.type: Easing.OutCubic } }
        SField { id: q; x: 10; y: 2; width: parent.width - 20; placeholder: "Search" }
        ListView {
            id: list
            y: 32; width: parent.width; height: 200; clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property string f: q.input.text.trim().toLowerCase()
            model: !t.open ? [] : f ? t.options.filter(o => (o.label + " " + o.sub).toLowerCase().includes(f)) : t.options
            onCountChanged: if (t.open && !f) { const i = t.options.findIndex(o => o.value === t.value); if (i >= 0) positionViewAtIndex(i, ListView.Center); }
            delegate: Item {
                id: d
                required property var modelData
                width: ListView.view.width; height: 28
                readonly property bool on: modelData.value === t.value
                Rectangle { x: 10; width: parent.width - 20; height: parent.height; radius: 6; color: dm.containsMouse ? Theme.accent : "transparent" }
                Sym { x: 16; anchors.verticalCenter: parent.verticalCenter; visible: d.on; text: "check"; size: 15; color: dm.containsMouse ? Theme.accentInk : Theme.accent }
                Txt { x: 36; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 220; text: d.modelData.label; color: dm.containsMouse ? Theme.accentInk : Theme.text }
                Txt { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: d.modelData.sub; font.pixelSize: Theme.textSm; color: dm.containsMouse ? Theme.accentInk : Theme.text2 }
                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { const o = t, v = d.modelData.value, same = d.on; o.open = false; if (!same) o.picked(v); } }
            }
        }
    }
    onOpenChanged: { q.input.text = ""; if (open) q.input.forceActiveFocus(); }
}
