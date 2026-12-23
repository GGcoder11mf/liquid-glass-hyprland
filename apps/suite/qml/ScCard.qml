import QtQuick
import Kit
// One shortcut in the library
Item {
    id: c
    property var sc
    property bool running: false
    property bool ready: false               // from the gallery: + instead of play
    signal run
    signal open
    signal menu
    readonly property color tone: sc.color ?? "#0a84ff"
    scale: ma.pressed ? 0.97 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    Rectangle {
        anchors.fill: parent; radius: 20
        gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(c.tone, 1.14) } GradientStop { position: 1; color: Qt.darker(c.tone, 1.18) } }
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
    }
    Rectangle { anchors.fill: parent; radius: 20; color: "white"; opacity: ma.containsMouse ? 0.07 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
    Sym { x: 14; y: 13; text: c.sc.icon ?? "bolt"; size: 27; fill: 1; color: "white" }
    Txt { x: 15; width: parent.width - 30; anchors.bottom: sb.top; anchors.bottomMargin: 1; text: c.sc.name; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: 1.02 }
    Txt { id: sb; x: 15; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; width: parent.width - 30; color: Qt.rgba(1, 1, 1, 0.78); font.pixelSize: 12; text: c.running ? "Running…" : c.sc.about ?? (n => n + (n === 1 ? " action" : " actions"))(c.sc.steps.filter(s => s.t !== "end" && s.t !== "else").length) }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? c.menu() : c.open() }
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 11; y: 11; width: 32; height: 32; radius: 16; color: Qt.rgba(1, 1, 1, pm.containsMouse ? 0.42 : 0.24)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Sym { anchors.centerIn: parent; text: c.ready ? "add" : c.running ? "stop" : "play_arrow"; size: 21; fill: 1; color: "white" }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: c.run() }
        Canvas {
            id: ring
            anchors.fill: parent; anchors.margins: -3; visible: c.running
            onPaint: { const x = getContext("2d"); x.reset(); x.strokeStyle = "white"; x.lineWidth = 2.4; x.lineCap = "round"; x.beginPath(); x.arc(width / 2, height / 2, width / 2 - 2, 0, 1.6 * Math.PI * 0.55); x.stroke(); }
            RotationAnimator on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: ring.visible }
        }
    }
}
