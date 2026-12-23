import QtQuick
import qs.services
import qs.widgets

// Row with a slider bound to Prefs[key]; `fmt` formats the value shown beside it.
SRow {
    id: t
    property string key: ""
    property real from: 0
    property real to: 1
    property real step: 0
    property int ticks: 0
    property var fmt: v => String(v)
    property real value: key ? Prefs[key] : 0
    signal moved(real value)
    Row {
        spacing: 10
        MacSlider {
            width: 200
            anchors.verticalCenter: parent.verticalCenter
            from: t.from; to: t.to; step: t.step; ticks: t.ticks
            value: t.value
            onMoved: v => { if (t.key) Prefs[t.key] = v; t.moved(v); }
        }
        Txt {
            width: 52
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: t.fmt(t.value)
            color: Theme.text2
            font.features: { "tnum": 1 }
        }
    }
}
