import QtQuick
// Push button: a capsule of glass; light spreads from the pointer while it is over it, and it gives a little when pressed.
Item {
    id: b
    property string text
    property bool primary: false
    property bool danger: false
    signal clicked
    implicitWidth: Math.max(72, l.implicitWidth + 28); implicitHeight: 28
    opacity: enabled ? 1 : 0.4
    property real give: ma.pressed ? 1 : 0
    Behavior on give { NumberAnimation { duration: Theme.still ? 0 : ma.pressed ? 90 : 260; easing.type: Easing.OutBack } }
    scale: 1 + 0.035 * give
    property real lit: ma.pressed ? 1.3 : ma.containsMouse ? 0.7 : 0
    Behavior on lit { NumberAnimation { duration: Theme.med } }
    ControlGlass { knobR_: Qt.rect(0, 0, b.width, b.height); color: b.primary ? b.base : Theme.fill; at: Qt.point(ma.mouseX, ma.mouseY); glow: b.lit }
    readonly property color base: danger ? Theme.red : Theme.accent
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Rectangle { anchors.fill: parent; anchors.margins: -2; radius: height / 2; color: "transparent"; border.width: 2; border.color: Theme.accent; opacity: 0.6; visible: b.activeFocus }
    Txt { id: l; anchors.centerIn: parent; text: b.text; font.weight: Font.Medium; color: b.primary ? Theme.accentInk : b.danger ? Theme.red : Theme.text }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
