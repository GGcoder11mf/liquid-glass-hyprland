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
            Item {
                id: box
                width: seg.width + 4; height: 26
                readonly property int idx: t.options.findIndex(o => o.value === t.value)
                readonly property Item it: idx >= 0 && rep.count ? rep.itemAt(idx) : null
                property real lx: it ? it.x : 0
                property real lw: it ? it.width : 0
                property real held: glide.running ? 1 : 0
                property bool ready: false
                Timer { interval: 200; running: true; onTriggered: box.ready = true }
                Behavior on lx { enabled: box.ready; NumberAnimation { id: glide; duration: Prefs.reduceMotion ? 0 : 460; easing.type: Easing.OutBack; easing.overshoot: 0.6 } }
                Behavior on lw { enabled: box.ready; NumberAnimation { duration: Prefs.reduceMotion ? 0 : 400; easing.type: Easing.OutCubic } }
                Behavior on held { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 260; easing.type: Easing.InOutCubic } }
                ControlGlass {
                    pad: 4
                    trackR: Qt.rect(0, 0, box.width, box.height); colorOff: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06); fillTo: -100
                    knobR_: box.it ? Qt.rect(2 + box.lx - 2 * box.held, 2 - 2.5 * box.held, box.lw + 4 * box.held, box.height - 4 + 5 * box.held) : Qt.rect(0, 0, 0, 0)
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : "white"; glass: box.held * 0.85; rim: Theme.dark ? 0.8 : 0.2; shadow: 0.12
                }
                Row {
                    id: seg
                    x: 2; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        id: rep
                        model: t.options
                        Item {
                            required property var modelData
                            readonly property bool on: modelData.value === t.value
                            width: Math.max(56, l.implicitWidth + 24); height: 22
                            Txt { id: l; anchors.centerIn: parent; text: parent.modelData.label; font.pixelSize: 12; font.weight: parent.on ? Font.DemiBold : Font.Normal }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.pick(parent.modelData.value) }
                        }
                    }
                }
            }
        }
    }
    // pop-up button
    Item {
        id: btn
        visible: !t.segmented
        width: t.segmented ? 0 : Math.max(110, cur.implicitWidth + 44); height: 24
        ControlGlass { knobR_: Qt.rect(0, 0, btn.width, btn.height); color: Theme.fill; at: Qt.point(ma.mouseX, ma.mouseY); glow: ma.pressed ? 1.3 : ma.containsMouse ? 0.7 : 0; Behavior on glow { NumberAnimation { duration: Theme.med } } }
        Txt { id: cur; x: 12; anchors.verticalCenter: parent.verticalCenter; text: t.currentLabel }
        Sym { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; text: "unfold_more"; size: 16; color: Theme.text2 }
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
                radius: 12
                color: Theme.dark ? Qt.rgba(0.15, 0.15, 0.17, Prefs.reduceTransparency ? 1 : 0.80) : Qt.rgba(0.97, 0.97, 0.98, Prefs.reduceTransparency ? 1 : 0.84)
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
