import QtQuick
import QtQuick.Effects
import Kit
import "wx.js" as W
// The map with its layers. Small (inside a card) it only shows; large it can be moved, zoomed and played through the next day and a half.
Item {
    id: v
    required property var w_
    property bool mini: false
    property bool active: false
    signal tapped
    property string kind: mini ? "rain" : Os.setting("layer", "rain")
    property var times: []
    property bool busy: false
    property int job: 0
    clip: !mini
    layer.enabled: mini; layer.effect: MultiEffect { maskEnabled: true; maskSource: round; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    Item { id: round; anchors.fill: parent; visible: false; layer.enabled: v.mini; layer.smooth: true; Rectangle { anchors.fill: parent; radius: 12 } }
    function go(p) { if (!p) return; m.lat = p.lat; m.lon = p.lon; if (!mini && m.zoom < 4) m.zoom = 5; ask.restart(); }
    Component.onCompleted: go(w_.place)
    onActiveChanged: if (active) { if (!m.covers()) ask.restart(); } else play.on = false
    // the values on an even grid over what is shown, and a good part around it
    Timer { id: ask; interval: v.mini ? 250 : 450; onTriggered: v.fetch() }
    function fetch() {
        if (!active || m.width < 20 || (m.covers() && Date.now() - got < 30 * 60000)) return;
        const b = m.bounds(1.6), cols = mini ? 9 : 14, rows = mini ? 9 : 12, dx = b.width / (cols - 1), dy = b.height / (rows - 1), la = [], lo = [];
        for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) { la.push((b.y + r * dy).toFixed(2)); lo.push((b.x + c * dx).toFixed(2)); }
        const key = "grid-" + [b.x, b.y, b.width, b.height].map(x => x.toFixed(1)).join("_") + "-" + cols + "x" + rows, mine = ++job;
        const use = j => {
            const t = [], r = [], s = [], d = [], n = j[0].hourly.time.length;
            for (const q of j) for (let i = 0; i < n; i++) { t.push(q.hourly.temperature_2m[i] ?? 0); r.push(q.hourly.precipitation[i] ?? 0); s.push(q.hourly.wind_speed_10m[i] ?? 0); d.push(q.hourly.wind_direction_10m[i] ?? 0); }
            times = j[0].hourly.time; got = Date.now(); m.setField(b.y, b.x, dy, dx, rows, cols, n, t, r, s, d); if (!play.on) m.hour = v.nowHour();
        };
        if (Wx.age(key) < 1800) { try { use(JSON.parse(Wx.read(key))); return; } catch (e) {} }
        busy = true;
        w_.get(`https://api.open-meteo.com/v1/forecast?latitude=${la.join(",")}&longitude=${lo.join(",")}&hourly=temperature_2m,precipitation,wind_speed_10m,wind_direction_10m&forecast_hours=36&timeformat=unixtime&timezone=GMT`,
            (j, raw) => { if (mine !== job) return; busy = false; use(j); Wx.write(key, raw); }, () => { if (mine === job) busy = false; });
    }
    property double got: 0
    function nowHour() { return times.length ? Math.max(0, Math.min(times.length - 1, (Date.now() / 1000 - times[0]) / 3600)) : 0; }

    WxMap {
        id: m
        anchors.fill: parent
        zoom: v.mini ? 5 : 5.4; kind: v.kind; dark: Theme.dark; names: true
        onViewChanged: { pins.tick++; if (!v.mini) ask.restart(); }
        onHourChanged: pins.tick++
        FrameAnimation { running: v.active && v.kind === "wind" && v.w_.active && !Theme.still; onTriggered: m.step(frameTime) }
    }
    Rectangle { anchors.fill: parent; visible: v.mini; color: "transparent"; radius: 12; border.width: 1; border.color: v.w_.line }
    MouseArea {
        anchors.fill: parent; enabled: v.mini; cursorShape: Qt.PointingHandCursor; onClicked: v.tapped()
    }
    // moving it
    Item {
        anchors.fill: parent; visible: !v.mini
        property point vel
        id: hand
        property point last
        property double at: 0
        MouseArea {
            anchors.fill: parent; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor; hoverEnabled: true
            onPressed: e => { hand.last = Qt.point(e.x, e.y); hand.vel = Qt.point(0, 0); hand.at = Date.now(); }
            onPositionChanged: e => { probe.at = Qt.point(e.x, e.y); if (!pressed) return; const n = Date.now(), dt = Math.max(1, n - hand.at) / 1000, dx = e.x - hand.last.x, dy = e.y - hand.last.y; m.pan(dx, dy); hand.vel = Qt.point(hand.vel.x * 0.6 + dx / dt * 0.4, hand.vel.y * 0.6 + dy / dt * 0.4); hand.last = Qt.point(e.x, e.y); hand.at = n; }
            onReleased: if (Date.now() - hand.at > 60 || Theme.still) hand.vel = Qt.point(0, 0)
            onDoubleClicked: e => glideZoom.by(1, e.x, e.y)
            onWheel: e => glideZoom.by((e.angleDelta.y || e.angleDelta.x) / 120 * 0.45, e.x, e.y)
            onExited: probe.at = Qt.point(-1, -1)
        }
        FrameAnimation { running: Math.abs(hand.vel.x) + Math.abs(hand.vel.y) > 8 && Date.now() - hand.at > 0 && !hand.children[0].pressed; onTriggered: { m.pan(hand.vel.x * frameTime, hand.vel.y * frameTime); const k = Math.exp(-frameTime * 4.5); hand.vel = Qt.point(hand.vel.x * k, hand.vel.y * k); } }
        FrameAnimation {
            id: glideZoom
            property real left: 0
            property point p
            function by(d, x, y) { left = Math.max(-3, Math.min(3, left + d)); p = Qt.point(x, y); if (Theme.still) { m.zoomAt(left, x, y); left = 0; } }
            running: Math.abs(left) > 0.002
            onTriggered: { const s = left * (1 - Math.exp(-frameTime * 11)); m.zoomAt(s, p.x, p.y); left -= s; }
        }
        PinchHandler { target: null; onActiveScaleChanged: d => m.zoomAt(Math.log2(d), centroid.position.x, centroid.position.y) }
    }
    // the places, with their value on this layer
    function value(o, l) { return !o || o.temp === undefined ? "" : l === "temp" ? W.temp(o.temp, w_.f) + "°" : l === "wind" ? W.speed(o.speed, w_.f) + "" : o.rain < 0.05 ? "0" : o.rain < 10 ? o.rain.toFixed(1) : Math.round(o.rain) + ""; }
    Repeater {
        id: pins
        property int tick: 0
        model: v.w_.found ? [v.w_.found] : v.w_.places
        Item {
            id: pin
            required property var modelData
            readonly property point p: { pins.tick; return m.toItem(modelData.lat, modelData.lon); }
            readonly property bool on: v.w_.place && v.w_.id(v.w_.place) === v.w_.id(modelData)
            readonly property string val: { pins.tick; v.times; if (!v.times.length) return "";
                const f = v.w_.info[v.w_.id(modelData)], n = v.nowHour(), h = f ? f.hours[f.at + Math.round(m.hour - n)] : null;      // the place's own forecast is exact, the grid is coarse
                return v.value(f && Math.abs(m.hour - n) < 0.05 ? { temp: f.now.temp, rain: f.now.rain, speed: f.now.wind } : h ? { temp: h.temp, rain: h.rain, speed: h.wind } : m.at(modelData.lat, modelData.lon), v.kind); }
            x: p.x; y: p.y; visible: p.x > -40 && p.y > -10 && p.x < v.width + 40 && p.y < v.height + 60; z: on ? 2 : 1
            Rectangle {
                width: Math.max(34, pt.implicitWidth + 16); height: 34; radius: 17; x: -width / 2; y: -44; color: pin.on ? Theme.accent : Theme.dark ? "#3a3f4a" : "#ffffff"; border.width: 2; border.color: pin.on ? "white" : Theme.dark ? Qt.rgba(1, 1, 1, 0.5) : Qt.rgba(0, 0, 0, 0.2)
                Rectangle { anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: -1 } width: 2; height: 9; color: parent.border.color }
                Txt { id: pt; visible: text !== ""; anchors.centerIn: parent; text: pin.val; font.weight: Font.Bold; font.pixelSize: 14; color: pin.on ? "white" : Theme.text }
                Sym { visible: pin.val === ""; anchors.centerIn: parent; text: "location_on"; size: 18; fill: 1; color: pin.on ? "white" : Theme.text }
                MouseArea { anchors.fill: parent; enabled: !v.mini; cursorShape: Qt.PointingHandCursor; onClicked: if (pin.on || v.w_.found) v.w_.view = "place"; else v.w_.choose(pin.modelData) }
            }
            Rectangle { width: 7; height: 7; radius: 4; x: -3.5; y: -3.5; color: "white"; border.width: 1.5; border.color: Qt.rgba(0, 0, 0, 0.5) }
        }
    }
    // the value under the pointer
    Rectangle {
        id: probe
        property point at: Qt.point(-1, -1)
        readonly property var o: { pins.tick; if (at.x < 0 || v.mini) return null; const g = m.toGeo(at.x, at.y); return m.at(g.y, g.x); }
        visible: !v.mini && at.x >= 0 && o !== null && o.temp !== undefined && !hand.children[0].pressed && at.y < v.height - 84
        x: Math.min(v.width - width - 8, at.x + 16); y: at.y + 16; width: pr.implicitWidth + 18; height: 24; radius: 12; color: Theme.popup; border.width: 1; border.color: Theme.separator
        Txt { id: pr; anchors.centerIn: parent; font.pixelSize: 12; font.weight: Font.Medium
            text: probe.visible && probe.o ? (v.kind === "rain" ? W.rain(Math.max(0, probe.o.rain), v.w_.f) + " an hour" : v.kind === "temp" ? W.temp(probe.o.temp, v.w_.f) + "°" : W.speed(probe.o.speed, v.w_.f) + " " + W.speedUnit(v.w_.f) + " from " + W.compass(probe.o.dir)) : "" }
    }
    // controls
    component Pane: Rectangle { color: Theme.popup; border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08); radius: 16; MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: e => e.accepted = true; onEntered: probe.at = Qt.point(-1, -1) } }
    Pane {
        visible: !v.mini; x: 14; y: 52; width: 148; height: 3 * 32 + 12
        Repeater {
            model: [["rain", "rainy", "Rain"], ["temp", "device_thermostat", "Temperature"], ["wind", "air", "Wind"]]
            SideRow { required property var modelData; required property int index; x: 6; y: 6 + index * 32; width: 136; height: 32; icon: modelData[1]; text: modelData[2]; active: v.kind === modelData[0]; onClicked: { v.kind = modelData[0]; Os.setSetting("layer", v.kind); } }
        }
    }
    Pane {
        visible: !v.mini; x: 14; y: 172; width: 62; height: lg.height + 34; radius: 14
        Txt { x: 10; y: 6; text: v.kind === "rain" ? (v.w_.f ? "in/h" : "mm/h") : v.kind === "temp" ? (v.w_.f ? "°F" : "°C") : W.speedUnit(v.w_.f); font.pixelSize: 10; font.weight: Font.Bold; color: Theme.text2 }
        Item {
            id: lg
            readonly property var s: m.stops(v.kind)
            x: 10; y: 26; height: (s.length - 1) * 17; width: 42
            Rectangle { id: lb; width: 7; height: parent.height; radius: 3.5; gradient: Gradient { id: gr }
                Component.onCompleted: paint(); Connections { target: v; function onKindChanged() { lb.paint(); } }
                function paint() { const l = m.stops(v.kind), o = []; l.forEach((s, i) => o.push(stop.createObject(lb, { position: 1 - i / (l.length - 1), color: s.c }))); gr.stops = o; }
                Component { id: stop; GradientStop {} } }
            Repeater { model: lg.s; Txt { required property var modelData; required property int index; x: 13; y: lg.height * (1 - index / Math.max(1, lg.s.length - 1)) - 7; height: 14; font.pixelSize: 10; color: Theme.text2; text: v.kind === "temp" ? W.temp(modelData.v, v.w_.f) : v.kind === "wind" ? W.speed(modelData.v, v.w_.f) : v.w_.f ? (modelData.v / 25.4).toFixed(2) : +modelData.v.toFixed(1) } }
        }
    }
    Pane {
        visible: !v.mini; anchors { right: parent.right; rightMargin: 14 } y: 52; width: 34; height: 101; radius: 17
        IconBtn { x: 2; y: 3; width: 30; height: 30; icon: "add"; tip: "Closer"; onClicked: glideZoom.by(1, v.width / 2, v.height / 2) }
        IconBtn { x: 2; y: 35; width: 30; height: 30; icon: "remove"; tip: "Further away"; onClicked: glideZoom.by(-1, v.width / 2, v.height / 2) }
        IconBtn { x: 2; y: 67; width: 30; height: 30; icon: "near_me"; tip: "Back to " + (v.w_.place?.name ?? ""); onClicked: v.go(v.w_.place) }
    }
    Pane {
        id: bar
        visible: !v.mini; anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter } width: Math.min(620, v.width - 28); height: 56; radius: 20
        IconBtn { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; icon: play.on ? "pause" : "play_arrow"; fill: 1; size: 24; enabled: v.times.length > 0; onClicked: { if (!play.on && m.hour > v.times.length - 1.2) m.hour = v.nowHour(); play.on = !play.on; } }
        Txt { x: 56; y: 8; font.weight: Font.DemiBold; font.pixelSize: 12
            text: { if (!v.times.length) return v.busy ? "Loading…" : v.w_.offline ? "No connection" : ""; pins.tick; const off = v.w_.d?.off ?? -new Date().getTimezoneOffset() * 60, s = new Date((v.times[0] + m.hour * 3600 + off) * 1000).toISOString(), t = new Date(Date.now() + off * 1000).toISOString(); return Math.abs(m.hour - v.nowHour()) < 0.05 ? "Now" : (s.slice(0, 10) === t.slice(0, 10) ? "Today" : W.weekday(s.slice(0, 10), true)) + ", " + W.clock(s, v.w_.h24); } }
        Txt { anchors { right: parent.right; rightMargin: 18 } y: 8; font.pixelSize: 11; color: Theme.text2; text: v.busy ? "Updating…" : v.times.length ? "Forecast, next " + v.times.length + " hours" : "" }
        Slide { x: 50; y: 28; width: parent.width - 66; from: 0; to: Math.max(1, v.times.length - 1); value: m.hour; enabled: v.times.length > 0; onMoved: x => { play.on = false; m.hour = x; } }
    }
    FrameAnimation { id: play; property bool on: false; running: on && v.active; onTriggered: { const n = m.hour + frameTime * 2.4; if (n >= v.times.length - 1) { m.hour = v.times.length - 1; on = false; } else m.hour = n; } }
    Timer { interval: 60000; running: v.active && !play.on; repeat: true; property real was: 0; onTriggered: { const n = v.nowHour(); if (Math.abs(m.hour - was) < 0.001 || Math.abs(m.hour - n) < 0.05) m.hour = n; was = n; if (Date.now() - v.got > 30 * 60000) ask.restart(); } }
}
