import QtQuick
// A capsule track with a lozenge of glass that glides to the chosen segment, swelling on the way.
Item {
    id: s
    property var options: []          // { value, icon | label, tip }
    property var value
    signal picked(var v)
    implicitWidth: row.implicitWidth + 4; implicitHeight: 28
    readonly property int idx: options.findIndex(o => o.value === value)
    readonly property Item it: s.idx >= 0 && rep.count ? rep.itemAt(s.idx) : null
    property real lx: it ? it.x : 0
    property real lw: it ? it.width : 0
    property real held: glide.running || down ? 1 : 0
    property bool down: false
    Behavior on lx { enabled: s.ready; NumberAnimation { id: glide; duration: Theme.still ? 0 : 460; easing.type: Easing.OutBack; easing.overshoot: 0.6 } }
    Behavior on lw { enabled: s.ready; NumberAnimation { duration: Theme.still ? 0 : 400; easing.type: Easing.OutCubic } }
    Behavior on held { NumberAnimation { duration: Theme.still ? 0 : 260; easing.type: Easing.InOutCubic } }
    property bool ready: false
    Timer { interval: 200; running: true; onTriggered: s.ready = true }
    ControlGlass {
        pad: 4
        trackR: Qt.rect(0, 0, s.width, s.height); colorOff: Theme.fill; fillTo: -100
        knobR_: s.it ? Qt.rect(2 + s.lx - 2 * s.held, 2 - 2.5 * s.held, s.lw + 4 * s.held, s.height - 4 + 5 * s.held) : Qt.rect(0, 0, 0, 0)
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : "white"; glass: s.held * 0.85; rim: Theme.dark ? 0.8 : 0.2; shadow: 0.12
    }
    Row {
        id: row
        x: 2; y: 2; height: parent.height - 4
        Repeater {
            id: rep
            model: s.options
            Item {
                required property var modelData
                width: modelData.icon ? 32 : tx.implicitWidth + 20; height: row.height
                Sym { visible: !!parent.modelData.icon; anchors.centerIn: parent; text: parent.modelData.icon ?? ""; size: 18; color: s.value === parent.modelData.value ? Theme.text : Theme.text2 }
                Txt { id: tx; visible: !parent.modelData.icon; anchors.centerIn: parent; text: parent.modelData.label ?? ""; font.pixelSize: 12; font.weight: Font.Medium }
                MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onPressed: { tp.hush = true; s.down = s.value === parent.modelData.value; } onReleased: s.down = false; onCanceled: s.down = false; onClicked: s.picked(parent.modelData.value) }
                Tip { id: tp; text: parent.modelData.tip ?? ""; on: m.containsMouse }
            }
        }
    }
}
