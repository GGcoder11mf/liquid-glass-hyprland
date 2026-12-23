import QtQuick

// Checkbox with an optional label: a rounded square of glass that fills with the accent colour.
Item {
    id: c
    property bool checked: false
    property string text: ""
    signal toggled(bool value)
    implicitWidth: 18 + (text ? tx.implicitWidth + 8 : 0); implicitHeight: 20
    opacity: enabled ? 1 : 0.4
    property real on: checked ? 1 : 0
    Behavior on on { NumberAnimation { duration: Theme.still ? 0 : 200; easing.type: Easing.OutCubic } }
    Item {
        y: 1; width: 18; height: 18
        ControlGlass {
            knobR_: Qt.rect(0, 0, 18, 18); radius: 6; at: Qt.point(ma.mouseX, ma.mouseY); glow: ma.pressed ? 1 : ma.containsMouse ? 0.35 : 0
            color: { const a = Theme.accent, b = Theme.fillHover, k = c.on; return Qt.rgba(b.r + (a.r - b.r) * k, b.g + (a.g - b.g) * k, b.b + (a.b - b.b) * k, b.a + (a.a - b.a) * k); }
        }
        Sym { anchors.centerIn: parent; text: "check"; size: 15; weight: 700; color: Theme.accentInk; opacity: c.on; scale: 0.5 + 0.5 * c.on }
    }
    Txt { id: tx; visible: c.text !== ""; x: 26; height: 20; text: c.text }
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled(!checked)
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: c.toggled(!c.checked) }
}
