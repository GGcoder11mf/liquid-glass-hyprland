import QtQuick
Rectangle {
    id: b
    property string text
    property bool primary: false
    property bool danger: false
    signal clicked
    implicitWidth: Math.max(72, l.implicitWidth + 28); implicitHeight: 28
    radius: 8
    opacity: enabled ? 1 : 0.4
    color: primary ? (ma.pressed ? Qt.darker(base, 1.2) : ma.containsMouse ? Qt.lighter(base, 1.08) : base) : ma.pressed ? Theme.fillPress : ma.containsMouse ? Theme.fillHover : Theme.fill
    readonly property color base: danger ? Theme.red : Theme.accent
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Rectangle { anchors.fill: parent; anchors.margins: -2; radius: 10; color: "transparent"; border.width: 2; border.color: Theme.accent; opacity: 0.6; visible: b.activeFocus }
    Txt { id: l; anchors.centerIn: parent; text: b.text; font.weight: Font.Medium; color: b.primary ? Theme.accentInk : b.danger ? Theme.red : Theme.text }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
