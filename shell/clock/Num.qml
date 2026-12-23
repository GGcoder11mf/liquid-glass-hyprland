import QtQuick
import qs.services

// One glyph (or short word) that glides to its next value. Tight box: exactly the ink height of a digit.
Item {
    id: n
    property string ch: ""
    property real px: 200
    property string family: "Inter Display"
    property int weight: 650
    property bool italic: false
    property real sx: 1
    property real sy: 1
    property real track: 0
    property bool motion: true
    property color ink: "white"
    property bool words: false                // text, not digits: normal line height
    property int time: 620
    property string _a: ""
    property string _b: ""
    property bool _flip: false
    property real _p: 1                       // 0 = old value … 1 = new value
    TextMetrics { id: tm; font.family: n.family; font.pixelSize: 200; font.weight: n.weight; font.italic: n.italic; text: "0" }
    readonly property real capY: tm.tightBoundingRect.y / 200 * px      // negative: above the baseline
    readonly property real capH: tm.tightBoundingRect.height / 200 * px
    readonly property Text cur: _flip ? b : a
    implicitWidth: cur.implicitWidth * sx
    implicitHeight: (words ? px * 1.02 : capH) * sy
    Behavior on implicitWidth { enabled: n.motion && run.running; NumberAnimation { duration: n.time * 0.7; easing.type: Easing.OutCubic } }
    onChChanged: {
        if (_a === "" && _b === "") { _a = ch; return; }
        if (!motion) { if (_flip) _b = ch; else _a = ch; return; }
        _p = 0; run.restart();
        if (_flip) _a = ch; else _b = ch;
        _flip = !_flip;
    }
    Component.onCompleted: if (_a === "" && !_flip) _a = ch
    NumberAnimation { id: run; target: n; property: "_p"; from: 0; to: 1; duration: Prefs.reduceMotion ? 1 : n.time; easing.type: Easing.OutQuint }
    component Glyph: Text {
        property bool on: false
        readonly property real k: on ? 1 - n._p : n._p
        anchors.horizontalCenter: parent.horizontalCenter
        y: n.words ? (n.implicitHeight - implicitHeight) / 2 : -(baselineOffset + n.capY) * n.sy + (on ? k : -k) * n.implicitHeight * 0.42
        text: ""
        visible: on || run.running
        opacity: on ? Math.min(1, n._p * 1.6) : Math.max(0, 1 - n._p * 2.2)
        color: n.ink
        font.family: n.family; font.pixelSize: n.px; font.weight: n.weight; font.italic: n.italic; font.letterSpacing: n.track
        font.features: { "tnum": 0, "ss01": 1 }
        renderType: Text.CurveRendering
        transform: Scale { origin.x: width / 2; xScale: n.sx; yScale: n.sy }
    }
    Glyph { id: a; text: n._a; on: !n._flip }
    Glyph { id: b; text: n._b; on: n._flip }
}
