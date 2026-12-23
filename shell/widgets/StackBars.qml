import QtQuick
import qs.services

// Columns made of coloured parts. bars: [{ parts: [n, …], label, tip }]; colours by part; `top` is the value at full height.
Item {
    id: sb
    property var bars: []
    property real most: 1
    property var hues: []
    property int picked: -1                  // the others step back
    property int thick: 22
    property real base: 0                    // room for the labels
    property color ink: Theme.text2
    property bool live: true
    property int over: -1
    signal hit(int i)
    Repeater {
        model: sb.bars.length
        Item {
            id: b
            required property int index
            readonly property var bar: sb.bars[index] ?? ({ parts: [] })
            readonly property real slot: sb.width / Math.max(1, sb.bars.length)
            x: index * slot; width: slot; height: sb.height
            readonly property var live: bar.parts.map((v, i) => ({ v: v, i: i })).filter(p => p.v > 0)
            readonly property real sum: bar.parts.reduce((a, v) => a + v, 0)
            readonly property real full: Math.max(0, sb.height - sb.base) * Math.min(1, sum / Math.max(1e-9, sb.most))
            opacity: sb.picked >= 0 && sb.picked !== index && sb.over !== index ? 0.42 : 1
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter; y: sb.height - sb.base - height; spacing: 2
                Repeater {
                    model: b.full >= 1 ? b.live.slice().reverse() : []
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: Math.min(sb.thick, b.slot - 2); color: sb.hues[modelData.i] ?? "gray"
                        height: Math.max(1.5, (b.full - 2 * (b.live.length - 1)) * modelData.v / b.sum)
                        topLeftRadius: index === 0 ? Math.min(4, width / 2, height) : 0; topRightRadius: topLeftRadius
                    }
                }
            }
            Txt { visible: sb.base > 0 && !!b.bar.label; anchors.horizontalCenter: parent.horizontalCenter; y: sb.height - height; height: 14; text: b.bar.label ?? ""; font.pixelSize: 11; color: sb.picked === b.index ? Theme.text : sb.ink; font.weight: sb.picked === b.index ? Font.DemiBold : Font.Normal }
            MouseArea {
                anchors.fill: parent; enabled: sb.live; hoverEnabled: true
                onContainsMouseChanged: if (containsMouse) sb.over = b.index; else if (sb.over === b.index) sb.over = -1
                onClicked: sb.hit(b.index)
            }
        }
    }
    // what the column under the pointer says
    Rectangle {
        id: tip
        readonly property var bar: sb.over >= 0 ? sb.bars[sb.over] : null
        visible: !!bar?.tip; z: 9
        width: tt.implicitWidth + 16; height: tt.implicitHeight + 10; radius: 8
        x: Math.max(0, Math.min(sb.width - width, (sb.over + 0.5) * sb.width / Math.max(1, sb.bars.length) - width / 2)); y: -height - 4
        color: Theme.dark ? "#3a3a3e" : "#ffffff"; border.width: 1; border.color: Theme.separator
        Txt { id: tt; anchors.centerIn: parent; text: tip.bar?.tip ?? ""; font.pixelSize: 11; textFormat: Text.PlainText; lineHeight: 1.15 }
    }
}
