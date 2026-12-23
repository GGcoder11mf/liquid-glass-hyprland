import QtQuick
import QtQuick.Shapes
import Kit
import "wx.js" as W
// One day in detail: choose the day and what to look at; the curve can be read off with the pointer.
Sheet {
    id: s
    required property var w_
    w: 660
    property int day: 0
    property string what: "temp"
    readonly property bool f: w_.f
    readonly property var kinds: [["temp", "Temperature"], ["feels", "Feels Like"], ["rain", "Rain"], ["wind", "Wind"], ["uv", "UV Index"], ["hum", "Humidity"], ["press", "Pressure"]]
    function show(i, k) { day = i; what = k ?? "temp"; open = true; }
    readonly property var d: w_.d?.days[day] ?? null
    readonly property var hours: d ? w_.d.hours.filter(h => h.t.slice(0, 10) === d.d) : []
    function num(h) { return what === "temp" ? (f ? h.temp * 1.8 + 32 : h.temp) : what === "feels" ? (f ? h.feels * 1.8 + 32 : h.feels) : what === "rain" ? h.pop : what === "wind" ? (f ? h.wind * 0.6214 : h.wind) : what === "uv" ? h.uv : what === "hum" ? h.hum : h.press; }
    function unit(v) { const r = Math.round(v); return what === "temp" || what === "feels" ? r + "°" : what === "rain" || what === "hum" ? r + "%" : what === "wind" ? r + " " + W.speedUnit(f) : what === "press" ? r + " hPa" : r + ""; }
    readonly property var vals: hours.map(num)
    readonly property var range: {
        if (!vals.length) return [0, 1, 1];
        if (what === "rain" || what === "hum") return [0, 100, 25];
        if (what === "uv") return [0, Math.max(11, ...vals), 3];
        let lo = Math.min(...vals), hi = Math.max(...vals); if (what === "wind") { lo = 0; hi = Math.max(hi, ...hours.map(h => (f ? 0.6214 : 1) * h.gust)); }
        const st = [1, 2, 5, 10, 20, 50].find(x => (hi - lo) / x <= 5) ?? 100; lo = Math.floor(lo / st - (what === "wind" ? 0 : 0.3)) * st; hi = Math.ceil(hi / st + 0.3) * st; return [lo, hi, st];
    }
    readonly property color hue: what === "rain" || what === "hum" ? (Theme.dark ? "#5ac8fa" : "#0a84e0") : what === "wind" ? (Theme.dark ? "#63e6be" : "#0c9b78") : what === "uv" ? (Theme.dark ? "#ffd60a" : "#c99a00") : what === "press" ? (Theme.dark ? "#bf9bff" : "#7d4fd6") : Theme.orange
    property int over: -1
    Item {
        width: parent.width; height: 52
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
            Repeater {
                model: s.w_.d?.days ?? []
                Hover { id: dd; required property var modelData; required property int index; width: 54; height: 52; radius: 12; active: s.day === index; activeColor: Theme.accent; onClicked: { s.day = index; s.over = -1; }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 6; text: dd.index ? W.weekday(dd.modelData.d) : "Today"; font.pixelSize: 11; font.weight: Font.Medium; color: dd.active ? Theme.accentInk : Theme.text2 }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 23; text: +dd.modelData.d.slice(8); font.pixelSize: 18; font.weight: Font.DemiBold; color: dd.active ? Theme.accentInk : Theme.text } }
            }
        }
    }
    Item {
        width: parent.width; height: 48
        Txt { id: bigV; text: s.over >= 0 && s.hours[s.over] ? s.unit(s.vals[s.over]) : s.d ? (s.what === "temp" ? `${W.temp(s.d.hi, s.f)}°  ` : s.what === "rain" ? W.rain(s.d.rain, s.f) : s.what === "wind" ? W.speed(s.d.wind, s.f) + " " + W.speedUnit(s.f) : s.what === "uv" ? Math.round(s.d.uv) + "  " + W.uv(s.d.uv) : s.vals.length ? s.unit(s.what === "feels" ? Math.max(...s.vals) : s.vals.reduce((a, b) => a + b, 0) / s.vals.length) : "") : ""; font.family: Theme.display; font.pixelSize: 26; font.weight: Font.Medium; height: 30 }
        Txt { visible: s.over < 0 && s.what === "temp"; anchors.left: bigV.right; anchors.baseline: bigV.baseline; text: s.d ? W.temp(s.d.lo, s.f) + "°" : ""; font.family: Theme.display; font.pixelSize: 26; font.weight: Font.Medium; color: Theme.text2 }
        Txt { y: 30; color: Theme.text2; font.pixelSize: 12; text: s.over >= 0 && s.hours[s.over] ? W.clock(s.hours[s.over].t, s.w_.h24) + "  ·  " + W.name(s.hours[s.over].code, s.hours[s.over].day) + (s.what === "rain" ? "  ·  " + W.rain(s.hours[s.over].rain, s.f) : s.what === "wind" ? "  ·  gusts " + W.speed(s.hours[s.over].gust, s.f) + ", from " + W.compass(s.hours[s.over].dir) : "")
            : s.what === "rain" ? "in total, " + (s.d?.pop ?? 0) + "% chance" : s.what === "wind" ? "strongest; gusts up to " + W.speed(s.d?.gust ?? 0, s.f) : s.what === "temp" ? W.name(s.d?.code ?? 0, true) : s.what === "uv" || s.what === "feels" ? "highest" : "on average" }
        Hover { id: kind; anchors.right: parent.right; y: 4; width: kt.implicitWidth + 44; height: 30; color: Theme.fill; radius: 15
            Txt { id: kt; x: 14; anchors.verticalCenter: parent.verticalCenter; text: s.kinds.find(k => k[0] === s.what)[1]; font.weight: Font.Medium } Sym { anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } text: "unfold_more"; size: 16; color: Theme.text2 }
            onClicked: s.w_.menu.popup(s.kinds.map(k => ({ text: k[1], checked: s.what === k[0], action: () => { s.what = k[0]; s.over = -1; } }))) }
    }
    Item {
        id: g
        width: parent.width; height: 230
        readonly property real gw: width - 46
        readonly property real gh: height - 22 - 24
        function px(i) { return i / Math.max(1, s.hours.length - 1) * gw; }
        function py(v) { return 24 + (1 - (v - s.range[0]) / (s.range[1] - s.range[0])) * gh; }
        Repeater { model: Math.floor((s.range[1] - s.range[0]) / s.range[2] + 0.001) + 1; Item { required property int index; readonly property real v: s.range[0] + index * s.range[2]; y: g.py(v); Rectangle { width: g.gw; height: 1; color: Theme.separator } Txt { x: g.gw + 8; y: -8; height: 16; font.pixelSize: 11; color: Theme.text2; text: parent.v + (["temp", "feels"].includes(s.what) ? "°" : ["rain", "hum"].includes(s.what) ? "%" : "") } } }
        Repeater { model: 4; Txt { required property int index; x: g.px(index * 6) + 2; y: g.height - 18; font.pixelSize: 11; color: Theme.text2; visible: s.hours.length > index * 6; text: s.hours[index * 6] ? W.clock(s.hours[index * 6].t, s.w_.h24, true) : "" } }
        Repeater { model: 12; Sym { required property int index; readonly property var h: s.hours[index * 2]; visible: !!h; x: g.px(index * 2) - 1; y: 0; size: 16; fill: 1; text: h ? W.icon(h.code, h.day) : ""; color: h ? W.tint(h.code, h.day, Theme.dark) : "white" } }
        readonly property var line: s.vals.map((v, i) => Qt.point(px(i), py(v)))
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; visible: g.line.length > 1 && s.what !== "rain"
            ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillGradient: LinearGradient { x1: 0; y1: 24; x2: 0; y2: 24 + g.gh; GradientStop { position: 0; color: Qt.alpha(s.hue, 0.42) } GradientStop { position: 1; color: Qt.alpha(s.hue, 0.04) } } PathPolyline { path: g.line.length ? [Qt.point(0, 24 + g.gh)].concat(g.line, [Qt.point(g.line[g.line.length - 1].x, 24 + g.gh)]) : [] } }
            ShapePath { strokeWidth: 3; strokeColor: s.hue; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: g.line } }
        }
        Repeater { model: s.what === "rain" ? s.vals : []; Rectangle { required property var modelData; required property int index; width: Math.max(4, g.gw / 24 - 4); x: Math.min(g.gw - width, index * g.gw / 24 + 2); y: g.py(modelData); height: 24 + g.gh - y; radius: 3; color: s.hue; opacity: s.over < 0 || s.over === index ? 0.9 : 0.4 } }
        // gone hours of today
        Rectangle { visible: s.day === 0 && !!s.w_.d; y: 24; height: g.gh; width: s.w_.d ? g.px(+s.w_.d.now.t.slice(11, 13) + +s.w_.d.now.t.slice(14, 16) / 60) : 0; color: Theme.dark ? Qt.rgba(0.16, 0.16, 0.18, 0.55) : Qt.rgba(0.96, 0.96, 0.97, 0.6) }
        Rectangle { visible: s.over >= 0 && s.what !== "rain"; x: g.px(s.over) - 0.5; y: 24; width: 1; height: g.gh; color: Theme.text2 }
        Rectangle { visible: s.over >= 0 && s.what !== "rain" && s.over < s.vals.length; width: 11; height: 11; radius: 6; x: g.px(s.over) - 5.5; y: s.over >= 0 && s.over < s.vals.length ? g.py(s.vals[s.over]) - 5.5 : 0; color: s.hue; border.width: 2; border.color: "white" }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: e => s.over = Math.max(0, Math.min(s.hours.length - 1, s.what === "rain" ? Math.floor(e.x / (g.gw / 24)) : Math.round(e.x / g.gw * (s.hours.length - 1)))); onExited: s.over = -1 }
    }
    Item { width: parent.width; height: 28; Btn { anchors.right: parent.right; text: "Done"; primary: true; onClicked: s.close() } }
}
