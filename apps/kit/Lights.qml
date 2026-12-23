import QtQuick
// Window buttons (shell/shaders/light.frag)
Row {
    id: r
    spacing: 8
    property var win
    property bool active: win ? win.active : true
    property bool flat: Theme.flatButtons
    property bool symbols: Theme.buttonSymbols             // always show the symbols
    property int held: -1
    property int over: 0
    readonly property bool hot: over > 0 || held >= 0
    signal hit(int which)                    // 0 close, 1 minimise, 2 zoom
    onHit: i => { if (!win) return; if (i === 0) win.close(); else if (i === 1) Os.minimize(); else Os.zoom(); }
    Repeater {
        model: ["#ff5f57", "#febc2e", "#28c840"]
        Item {
            id: l
            required property color modelData
            required property int index
            width: 12; height: 12
            property real grow: 1
            property point lean: Qt.point(0, 0)
            // it swells under the finger, follows a little, and springs back when let go
            Behavior on grow { SpringAnimation { spring: 5.2; damping: 0.22; epsilon: 0.002 } }
            Behavior on lean { enabled: !ma.pressed; PropertyAnimation { duration: 260; easing.type: Easing.OutBack } }
            z: grow > 1.01 ? 1 : 0
            ShaderEffect {
                anchors.centerIn: parent
                width: 28; height: 28
                readonly property real box: width
                readonly property real size: 12 * l.grow
                readonly property real kind: l.index + 1
                readonly property real ink: r.hot || r.symbols ? 1 : 0
                readonly property bool lit: r.active || r.hot
                readonly property real glass: r.flat || !lit ? 0 : 1
                readonly property point off: l.lean
                readonly property color tone: lit ? l.modelData : Theme.dark ? "#58585c" : "#cfcfd3"
                fragmentShader: "qrc:/qt/qml/Kit/light.frag.qsb"
            }
            MouseArea {
                id: ma
                anchors.fill: parent; anchors.margins: -4
                property point from
                hoverEnabled: true
                onContainsMouseChanged: r.over += containsMouse ? 1 : -1
                onPressed: m => { from = Qt.point(m.x, m.y); r.held = l.index; l.grow = 1.3; }
                onPositionChanged: m => { const s = v => 5 * Math.tanh(v / 40); if (pressed) l.lean = Qt.point(s(m.x - from.x), s(m.y - from.y)); }
                onReleased: m => { r.held = -1; l.grow = 1; l.lean = Qt.point(0, 0); if (containsMouse) r.hit(l.index); }
                onCanceled: { r.held = -1; l.grow = 1; l.lean = Qt.point(0, 0); }
            }
        }
    }
}
