import QtQuick
import Quickshell
import qs.services
import qs.widgets

// Row with a pop-up button (or a segmented control) bound to Prefs[key].
// options: [{ value, label }]
SRow {
    id: t
    property string key: ""
    property var options: []
    property bool segmented: false
    property var value: key ? Prefs[key] : ""
    signal picked(var value)
    function pick(v) { if (key) Prefs[key] = v; picked(v); }
    readonly property string currentLabel: (options.find(o => o.value === value) ?? { label: String(value) }).label

    // segmented (only created when used: a hidden row would still take its width)
    Loader {
        active: t.segmented
        sourceComponent: Component {
            Rectangle {
                width: seg.width + 4; height: 26; radius: 7
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
                Row {
                    id: seg
                    x: 2; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: t.options
                        Rectangle {
                            required property var modelData
                            readonly property bool on: modelData.value === t.value
                            width: Math.max(56, l.implicitWidth + 22); height: 22; radius: 5
                            color: on ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : "white") : "transparent"
                            Txt { id: l; anchors.centerIn: parent; text: parent.modelData.label; font.pixelSize: 12; font.weight: parent.on ? Font.DemiBold : Font.Normal }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.pick(parent.modelData.value) }
                        }
                    }
                }
            }
        }
    }
    // pop-up button
    Rectangle {
        id: btn
        visible: !t.segmented
        width: t.segmented ? 0 : Math.max(110, cur.implicitWidth + 40); height: 24; radius: 6
        color: ma.containsMouse ? Theme.fillHover : Theme.fill
        Txt { id: cur; x: 10; anchors.verticalCenter: parent.verticalCenter; text: t.currentLabel }
        Sym { anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; text: "unfold_more"; size: 16; color: Theme.text2 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pop.visible = !pop.visible }

        PopupWindow {
            id: pop
            anchor.item: btn
            anchor.rect.y: btn.height + 4
            implicitWidth: Math.max(btn.width, list.implicitWidth + 12)
            implicitHeight: list.implicitHeight + 12
            color: "transparent"
            Rectangle {
                anchors.fill: parent
                radius: 10
                color: Theme.dark ? "#2a2a2e" : "#f6f6f8"
                border.width: 1
                border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1)
                Column {
                    id: list
                    x: 6; y: 6
                    Repeater {
                        model: t.options
                        Rectangle {
                            required property var modelData
                            width: Math.max(pop.width - 12, it.implicitWidth + 40); height: 24; radius: 5
                            color: im.containsMouse ? Theme.accent : "transparent"
                            Sym { x: 4; anchors.verticalCenter: parent.verticalCenter; visible: parent.modelData.value === t.value; text: "check"; size: 14; color: im.containsMouse ? Theme.accentInk : Theme.text }
                            Txt { id: it; x: 22; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.label; color: im.containsMouse ? Theme.accentInk : Theme.text }
                            MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; onClicked: { t.pick(parent.modelData.value); pop.visible = false; } }
                        }
                    }
                }
            }
        }
    }
}
