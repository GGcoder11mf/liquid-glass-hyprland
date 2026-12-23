import QtQuick
Rectangle {
    id: s
    property var options: []          // { value, icon | label, tip }
    property var value
    signal picked(var v)
    implicitWidth: row.implicitWidth + 4; implicitHeight: 28
    radius: 8; color: Theme.fill
    readonly property int idx: options.findIndex(o => o.value === value)
    Rectangle { visible: s.idx >= 0; readonly property Item it: rep.count ? rep.itemAt(s.idx) : null; x: 2 + (it ? it.x : 0); y: 2; width: it ? it.width : 0; height: parent.height - 4; radius: 6; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : "white"; Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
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
                MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onPressed: tp.hush = true; onClicked: s.picked(parent.modelData.value) }
                Tip { id: tp; text: parent.modelData.tip ?? ""; on: m.containsMouse }
            }
        }
    }
}
