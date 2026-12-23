import QtQuick
import QtQuick.Shapes
import Kit
import "wx.js" as W
// Weather: places on the left; the hours, ten days and everything else on the right; maps of rain, temperature and wind.
Frame {
    id: w
    width: 1060; height: 740; minimumWidth: 700; minimumHeight: 480
    title: "Weather"
    readonly property bool narrow: width < 860
    side: narrow && !peek ? 0 : 236
    property bool peek: false
    readonly property bool h24: Os.prefs.clock24h ?? false
    readonly property bool f: Os.prefs.fahrenheit ?? false
    property var here: null                                    // { name, lat, lon }: by the network address
    property var saved: { try { return JSON.parse(Os.setting("places", "[]")); } catch (e) { return []; } }
    readonly property var places: (here ? [Object.assign({ mine: true }, here)] : []).concat(saved)
    property string sel: Os.setting("sel", "")
    onSelChanged: Os.setSetting("sel", sel)
    function id(p) { return p.mine ? "here" : p.lat.toFixed(2) + "," + p.lon.toFixed(2); }
    readonly property var place: found ?? places.find(p => id(p) === sel) ?? places[0] ?? null
    property var found: null                                   // a search result being looked at, not saved yet
    property var info: ({})                                    // id → digest
    property var air: ({})
    readonly property var d: place ? info[id(place)] ?? null : null
    readonly property var aq: place ? air[id(place)] ?? null : null
    property bool offline: false
    property string view: "place"                              // place, map
    property date now: new Date()
    Timer { interval: 20000; running: true; repeat: true; onTriggered: w.now = new Date() }

    // ── fetching ──
    function get(url, ok, fail) {
        const x = new XMLHttpRequest(); x.timeout = 20000;
        x.onreadystatechange = () => { if (x.readyState !== XMLHttpRequest.DONE) return; let j = null; try { if (x.status === 200) j = JSON.parse(x.responseText); } catch (e) {} if (j) { w.offline = false; ok(j, x.responseText); } else { if (x.status === 0) w.offline = true; if (fail) fail(); } };
        x.open("GET", url); x.send();
    }
    function locate(force) {
        try { const c = JSON.parse(Wx.read("here")); if (c.lat !== undefined) here = c; } catch (e) {}
        if (here && !force && Wx.age("here") < 6 * 3600) return;
        get("https://wttr.in/?format=j1", j => {
            const a = j.nearest_area[0], o = { name: a.areaName[0].value, lat: +a.latitude, lon: +a.longitude };
            Wx.write("here", JSON.stringify(o)); w.here = o;
        });
    }
    function load(p, force) {
        if (!p) return;
        const k = id(p), key = "at-" + p.lat.toFixed(2) + "_" + p.lon.toFixed(2);
        if (!info[k]) { try { const j = JSON.parse(Wx.read(key)); put("info", k, W.digest(j)); if (j.air) put("air", k, j.air); } catch (e) {} }
        if (!force && Wx.age(key) < 600 && info[k]) return;
        get(`https://api.open-meteo.com/v1/forecast?latitude=${p.lat}&longitude=${p.lon}&timezone=auto&forecast_days=10&past_days=1&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m`
            + "&hourly=temperature_2m,apparent_temperature,dew_point_2m,relative_humidity_2m,precipitation_probability,precipitation,weather_code,visibility,uv_index,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,pressure_msl"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max&minutely_15=precipitation&forecast_minutely_15=12", j => {
            put("info", k, W.digest(j));
            const keep = a => { j.air = a; Wx.write(key, JSON.stringify(j)); };
            get(`https://air-quality-api.open-meteo.com/v1/air-quality?latitude=${p.lat}&longitude=${p.lon}&timezone=auto&current=us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide`, a => { put("air", k, a.current); keep(a.current); }, () => keep(null));
        });
    }
    function put(what, k, v) { const o = Object.assign({}, w[what]); o[k] = v; w[what] = o; }
    function all(force) { for (const p of places) load(p, force); if (found) load(found, force); }
    onPlacesChanged: Qt.callLater(all)
    onFoundChanged: if (found) load(found)
    Timer { interval: 15 * 60000; repeat: true; running: w.visible; onTriggered: { w.locate(); w.all(true); } }
    onActiveChanged: if (active) { now = new Date(); all(); }
    Component.onCompleted: { locate(); all(); cmd(Sys.args); }
    Connections { target: Os; function onCommand(a) { w.cmd(a); } }
    function cmd(a) { if (a[0] === "map") view = "map"; else if (a[0] === "here") { found = null; sel = "here"; view = "place"; } }
    function keep(l) { saved = l; Os.setSetting("places", JSON.stringify(l)); }
    function add(p) { if (!saved.some(x => id(x) === id(p))) keep(saved.concat([p])); sel = id(p); found = null; search.text = ""; }
    function drop(p) { keep(saved.filter(x => id(x) !== id(p))); if (sel === id(p)) sel = ""; }
    function choose(p) { found = null; sel = id(p); if (view === "map") map.go(p); flick.contentY = 0; if (narrow) peek = false; }

    Shortcut { sequence: "Ctrl+F"; onActivated: { w.peek = true; search.input.forceActiveFocus(); } }
    Shortcut { sequence: "Ctrl+M"; onActivated: w.view = w.view === "map" ? "place" : "map" }
    Shortcut { sequence: "Ctrl+R"; onActivated: { w.locate(true); w.all(true); } }
    Shortcut { sequence: "Escape"; onActivated: if (day.open) day.open = false; else if (w.view === "map") w.view = "place"; else if (w.found) w.found = null }

    // ── the sky ──
    readonly property var skyC: d ? W.sky(d.now.code, d.now.day) : ["#3a4a62", "#6d7f96"]
    Rectangle {
        id: tintBox
        anchors.fill: parent; radius: 12; visible: w.view === "place"
        property color a: w.skyC[0]
        property color b: w.skyC[1]
        Behavior on a { ColorAnimation { duration: Theme.still ? 0 : 700 } }
        Behavior on b { ColorAnimation { duration: Theme.still ? 0 : 700 } }
        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(tintBox.a, Theme.solid ? 1 : Theme.dark ? 0.46 : w.onDark ? 0.78 : 0.50) } GradientStop { position: 1; color: Qt.alpha(tintBox.b, Theme.solid ? 1 : Theme.dark ? 0.30 : w.onDark ? 0.66 : 0.42) } }
    }
    ShaderEffect {
        id: skyFx
        x: w.side; width: parent.width - x; height: parent.height
        visible: w.view === "place" && w.d !== null
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property var fall: w.d ? W.falls(w.d.now.code) : ({ rain: 0, snow: 0 })
        property real rain: fall.rain
        property real snow: fall.snow
        property real cloud: w.d ? Math.min(1, Math.max(w.d.now.cloud / 100, w.d.now.code >= 3 ? 0.8 : 0)) : 0
        property real stars: w.d && !w.d.now.day ? Math.max(0, 1 - cloud * 1.2) : 0
        property real slant: w.d ? Math.max(-1, Math.min(1, -Math.sin(w.d.now.dir * Math.PI / 180) * w.d.now.wind / 40)) : 0
        property real dark: Theme.dark || (w.d && !w.d.now.day) ? 1 : 0
        property real t: 12
        Timer { interval: 33; repeat: true; running: w.visible && w.active && !Theme.still && w.view === "place" && w.d !== null; onTriggered: skyFx.t += 0.033 }
        fragmentShader: "qrc:/qt/qml/Suite/sky.frag.qsb"
    }
    readonly property bool onDark: Theme.dark || (view === "place" && !!d && !d.now.day)
    readonly property color ink: onDark ? Qt.rgba(1, 1, 1, 0.96) : Qt.rgba(0, 0, 0, 0.88)
    readonly property color ink2: onDark ? Qt.rgba(1, 1, 1, 0.66) : Qt.rgba(0, 0, 0, 0.60)
    readonly property color ink3: onDark ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(0, 0, 0, 0.36)
    readonly property color line: onDark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.11)
    component T: Txt { color: w.ink }

    // ── places ──
    Item {
        id: left
        width: 236; height: parent.height; x: w.side - 236; clip: true; visible: x > -236
        Behavior on x { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Field { id: search; x: 18; y: 52; width: 200; icon: "search"; placeholder: "Search for a city"; clearable: true; onTextChanged: { seek.take = false; seek.restart(); } onEscaped: w.contentItem.forceActiveFocus(); onAccepted: if (hits.count && !seek.running && !seek.out) seek.first(); else seek.take = true }
        Timer { id: seek; interval: 260; property bool take: false; property bool out: false
            function first() { if (!hits.count) return; w.found = hits.model[0]; w.view = "place"; search.text = ""; }
            onTriggered: { const q = search.text.trim(); if (q.length < 2) { hits.model = []; return; } out = true; w.get("https://geocoding-api.open-meteo.com/v1/search?count=8&language=en&name=" + encodeURIComponent(q), j => { out = false; if (search.text.trim() !== q) return; hits.model = (j.results ?? []).map(r => ({ name: r.name, area: [r.admin1, r.country].filter(x => x && x !== r.name).join(", "), lat: r.latitude, lon: r.longitude })); if (take) first(); }, () => out = false); } }
        ListView {
            id: hits
            x: 10; y: 88; width: 216; height: parent.height - 98; clip: true; visible: search.text.trim().length > 1; boundsBehavior: Flickable.StopAtBounds
            model: []
            delegate: Hover {
                required property var modelData
                width: 216; height: 44; radius: 9
                Txt { x: 12; y: 5; width: 192; text: parent.modelData.name; font.weight: Font.DemiBold }
                Txt { x: 12; y: 23; width: 192; text: parent.modelData.area; font.pixelSize: 11; color: Theme.text2 }
                onClicked: { w.found = modelData; w.view = "place"; search.text = ""; }
            }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 20; visible: !hits.count && !seek.running; text: "Nothing found"; color: Theme.text2 }
        }
        ListView {
            id: list
            x: 10; y: 92; width: 216; height: parent.height - 102; clip: true; visible: !hits.visible; spacing: 8; boundsBehavior: Flickable.StopAtBounds
            model: w.places
            delegate: Item {
                id: pc
                required property var modelData
                readonly property var pd: w.info[w.id(modelData)] ?? null
                readonly property bool on: !w.found && w.place && w.id(w.place) === w.id(modelData)
                width: 216; height: 86
                scale: pm.pressed ? 0.98 : 1
                Behavior on scale { NumberAnimation { duration: Theme.fast } }
                Rectangle {
                    anchors.fill: parent; radius: 14
                    readonly property var c: pc.pd ? W.sky(pc.pd.now.code, pc.pd.now.day) : ["#55606f", "#7a8594"]
                    gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(pcBox.c[0], pc.on ? 0.92 : 0.66) } GradientStop { position: 1; color: Qt.alpha(pcBox.c[1], pc.on ? 0.92 : 0.66) } }
                    id: pcBox
                    border.width: pc.on ? 2 : 1; border.color: pc.on ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.16)
                }
                component P: Txt { color: "white" }
                P { x: 12; y: 9; width: 130; text: pc.modelData.mine ? "My Location" : pc.modelData.name; font.pixelSize: 15; font.weight: Font.Bold }
                P { x: 12; y: 29; width: 130; font.pixelSize: 11; font.weight: Font.Medium; opacity: 0.85; text: pc.modelData.mine ? pc.modelData.name : pc.pd ? W.clock(new Date(w.now.getTime() + pc.pd.off * 1000).toISOString(), w.h24) : "" }
                P { anchors { right: parent.right; rightMargin: 12 } y: 5; text: pc.pd ? W.temp(pc.pd.now.temp, w.f) + "°" : "–"; font.family: Theme.display; font.pixelSize: 34; font.weight: Font.Light }
                P { x: 12; anchors { bottom: parent.bottom; bottomMargin: 9 } width: 112; text: pc.pd ? W.name(pc.pd.now.code, pc.pd.now.day) : ""; font.pixelSize: 11; font.weight: Font.Medium; opacity: 0.9 }
                P { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 9 } text: pc.pd ? `H:${W.temp(pc.pd.days[0].hi, w.f)}°  L:${W.temp(pc.pd.days[0].lo, w.f)}°` : ""; font.pixelSize: 11; font.weight: Font.Medium; opacity: 0.9 }
                MouseArea {
                    id: pm
                    anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => { if (m.button === Qt.LeftButton) { w.choose(pc.modelData); return; }
                        const i = w.saved.findIndex(x => w.id(x) === w.id(pc.modelData)), l = w.saved.slice();
                        const mv = k => { l.splice(i + k, 0, l.splice(i, 1)[0]); w.keep(l); };
                        w.menu.popup([{ text: "Show on Map", icon: "map", action: () => { w.choose(pc.modelData); w.view = "map"; map.go(pc.modelData); } }].concat(i < 0 ? [{ text: "Find My Location Again", icon: "my_location", action: () => w.locate(true) }] :
                            [{ separator: true }, { text: "Move Up", icon: "arrow_upward", enabled: i > 0, action: () => mv(-1) }, { text: "Move Down", icon: "arrow_downward", enabled: i < l.length - 1, action: () => mv(1) }, { separator: true }, { text: "Remove", icon: "delete", danger: true, action: () => w.drop(pc.modelData) }]));
                    }
                }
            }
        }
    }

    // ── the chosen place ──
    component Card: Item {
        id: card
        property string icon: ""
        property string label: ""
        property bool tap: false
        signal tapped
        default property alias inner: cb.data
        Rectangle { anchors.fill: parent; radius: 16; color: w.onDark ? Qt.rgba(1, 1, 1, cm.containsMouse && card.tap ? 0.10 : 0.065) : Qt.rgba(1, 1, 1, cm.containsMouse && card.tap ? 0.46 : 0.34); border.width: 1; border.color: w.onDark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.5); Behavior on color { ColorAnimation { duration: Theme.fast } } }
        MouseArea { id: cm; anchors.fill: parent; enabled: card.tap; hoverEnabled: true; onClicked: card.tapped() }
        Row { x: 14; y: 10; spacing: 5; opacity: 0.9
            Sym { text: card.icon; size: 14; color: w.ink2; fill: 1 }
            Txt { text: card.label; font.pixelSize: 11; font.weight: Font.DemiBold; color: w.ink2; height: 14 } }
        Item { id: cb; x: 14; y: 32; width: parent.width - 28; height: parent.height - 44 }
    }
    Flickable {
        id: flick
        x: w.side; y: w.barH; width: parent.width - x; height: parent.height - y; visible: w.view === "place" && w.d !== null
        contentHeight: col.height + 22; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            readonly property real room: Math.min(flick.width - 40, 940)
            readonly property int n: room >= 720 ? 4 : room >= 520 ? 3 : 2
            readonly property real cw: (room - 12 * (n - 1)) / n
            x: (flick.width - room) / 2; width: room; spacing: 12
            Column {
                width: parent.width; bottomPadding: 14; spacing: 0
                T { anchors.horizontalCenter: parent.horizontalCenter; text: w.place?.name ?? ""; font.family: Theme.display; font.pixelSize: 28; font.weight: Font.Medium }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: (w.d ? W.temp(w.d.now.temp, w.f) : "–") + "°"; leftPadding: 22; font.family: Theme.display; font.pixelSize: 88; font.weight: Font.Thin; height: 96 }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: w.d ? W.name(w.d.now.code, w.d.now.day) : ""; font.pixelSize: 16; font.weight: Font.Medium; color: w.ink2 }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: w.d ? `H:${W.temp(w.d.days[0].hi, w.f)}°   L:${W.temp(w.d.days[0].lo, w.f)}°` : ""; font.pixelSize: 16; font.weight: Font.Medium; height: 24 }
            }
            // the next 24 hours
            Card {
                width: parent.width; height: 146; icon: "schedule"; label: w.d ? W.outlook(w.d, w.f, w.h24) : ""
                ListView {
                    id: hl
                    anchors.fill: parent; anchors.leftMargin: -6; anchors.rightMargin: -6; orientation: ListView.Horizontal; clip: true; boundsBehavior: Flickable.StopAtBounds
                    model: {
                        if (!w.d) return [];
                        const o = w.d.hours.slice(w.d.at, w.d.at + 25).map((h, i) => ({ h: h, first: i === 0, t: h.t }));
                        for (const y of w.d.days.slice(0, 2)) for (const [s, k] of [[y.rise, "rise"], [y.set, "set"]]) if (s > w.d.now.t && s < o[o.length - 1].t) o.push({ sun: k, t: s });
                        return o.sort((a, b) => a.t < b.t ? -1 : a.t > b.t ? 1 : a.sun ? 1 : -1);
                    }
                    delegate: Item {
                        id: hr
                        required property var modelData
                        width: modelData.sun ? 66 : 54; height: hl.height
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 6; text: hr.modelData.first ? "Now" : W.clock(hr.modelData.t, w.h24, !hr.modelData.sun); font.pixelSize: 12; font.weight: Font.DemiBold }
                        Sym { anchors.horizontalCenter: parent.horizontalCenter; y: 31; size: 24; fill: 1; text: hr.modelData.sun ? (hr.modelData.sun === "rise" ? "wb_sunny" : "wb_twilight") : W.icon(hr.modelData.first ? w.d.now.code : hr.modelData.h.code, hr.modelData.h.day); color: hr.modelData.sun ? "#ffb340" : W.tint(hr.modelData.first ? w.d.now.code : hr.modelData.h.code, hr.modelData.h.day, w.onDark) }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 55; visible: !!hr.modelData.h && hr.modelData.h.pop >= 15 && ["rainy", "thunderstorm", "weather_snowy"].includes(W.icon(hr.modelData.h.code, true)); text: hr.modelData.h ? hr.modelData.h.pop + "%" : ""; font.pixelSize: 10; font.weight: Font.Bold; color: w.onDark ? "#7cc4ff" : "#0a6fd6" }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 74; text: hr.modelData.sun ? (hr.modelData.sun === "rise" ? "Sunrise" : "Sunset") : W.temp(hr.modelData.first ? w.d.now.temp : hr.modelData.h.temp, w.f) + "°"; font.pixelSize: hr.modelData.sun ? 13 : 16; font.weight: Font.Medium }
                    }
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: e => { const v = e.angleDelta.x || (e.modifiers & Qt.ShiftModifier ? e.angleDelta.y : 0); if (v) hl.contentX = Math.max(0, Math.min(hl.contentWidth - hl.width, hl.contentX - v)); else e.accepted = false; } }
                }
            }
            // ten days, and the map beside them
            Row {
                spacing: 12
                Card {
                    id: ten
                    width: col.n > 2 ? col.cw * 2 + 12 + (col.n === 3 ? 0 : 0) : col.room; height: 44 + 10 * 34; icon: "calendar_month"; label: (w.d?.days.length ?? 10) + "-Day Forecast"
                    readonly property real lo: Math.min(...(w.d?.days ?? []).map(x => x.lo))
                    readonly property real hi: Math.max(...(w.d?.days ?? []).map(x => x.hi))
                    Repeater {
                        model: w.d?.days ?? []
                        Hover {
                            id: dr
                            required property var modelData
                            required property int index
                            x: -8; width: ten.width - 12; y: index * 34; height: 34; radius: 9
                            Rectangle { visible: dr.index > 0 && !dr.hovered; x: 8; width: parent.width - 16; height: 1; color: w.line }
                            T { x: 8; anchors.verticalCenter: parent.verticalCenter; text: dr.index ? W.weekday(dr.modelData.d) : "Today"; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Sym { x: 66; y: dr.modelData.pop >= 20 ? 3 : 7; text: W.icon(dr.modelData.code, true); size: 20; fill: 1; color: W.tint(dr.modelData.code, true, w.onDark) }
                            T { x: 66; width: 20; horizontalAlignment: Text.AlignHCenter; y: 21; visible: dr.modelData.pop >= 20; text: dr.modelData.pop + "%"; elide: Text.ElideNone; font.pixelSize: 9; font.weight: Font.Bold; color: w.onDark ? "#7cc4ff" : "#0a6fd6" }
                            T { x: 98; width: 34; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: W.temp(dr.modelData.lo, w.f) + "°"; font.pixelSize: 14; font.weight: Font.Medium; color: w.ink2 }
                            Rectangle {
                                id: track
                                x: 144; width: parent.width - 144 - 48; height: 5; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: w.onDark ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(0, 0, 0, 0.10)
                                readonly property real span: Math.max(1, ten.hi - ten.lo)
                                Rectangle {
                                    x: (dr.modelData.lo - ten.lo) / track.span * track.width; width: Math.max(6, (dr.modelData.hi - dr.modelData.lo) / track.span * track.width); height: 5; radius: 3
                                    function c(t) { const s = [[-10, 0x64, 0x8c, 0xff], [2, 0x5a, 0xc8, 0xfa], [12, 0x5f, 0xd8, 0xa8], [19, 0xc3, 0xdc, 0x55], [25, 0xff, 0xcc, 0x33], [31, 0xff, 0x9a, 0x2e], [38, 0xff, 0x4d, 0x3a]]; if (t <= s[0][0]) return Qt.rgba(s[0][1] / 255, s[0][2] / 255, s[0][3] / 255, 1); for (let i = 1; i < s.length; i++) if (t <= s[i][0]) { const a = s[i - 1], b = s[i], k = (t - a[0]) / (b[0] - a[0]); return Qt.rgba((a[1] + (b[1] - a[1]) * k) / 255, (a[2] + (b[2] - a[2]) * k) / 255, (a[3] + (b[3] - a[3]) * k) / 255, 1); } return Qt.rgba(1, 0.3, 0.23, 1); }
                                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: track.children[0].c(dr.modelData.lo) } GradientStop { position: 0.5; color: track.children[0].c((dr.modelData.lo + dr.modelData.hi) / 2) } GradientStop { position: 1; color: track.children[0].c(dr.modelData.hi) } }
                                }
                                Rectangle { visible: dr.index === 0; width: 9; height: 9; radius: 4.5; y: -2; x: Math.max(0, Math.min(1, ((w.d?.now.temp ?? 0) - ten.lo) / track.span)) * track.width - 4.5; color: "white"; border.width: 1.5; border.color: Qt.rgba(0, 0, 0, 0.4) }
                            }
                            T { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: W.temp(dr.modelData.hi, w.f) + "°"; font.pixelSize: 14; font.weight: Font.Medium }
                            onClicked: day.show(index)
                        }
                    }
                }
                Card {
                    visible: col.n > 2; width: col.n === 3 ? col.cw : col.cw * 2 + 12; height: ten.height; icon: "rainy"; label: "Rain Map"; tap: true; onTapped: w.view = "map"
                    WxMapView { id: mini; anchors.fill: parent; anchors.margins: -8; anchors.topMargin: 0; anchors.bottomMargin: -4; mini: true; w_: w; active: flick.visible && parent.visible; onTapped: { w.view = "map"; } }
                }
            }
            Grid {
                columns: col.n; spacing: 12
                component Small: Card { width: col.cw; height: Math.max(150, Math.min(172, col.cw)); tap: true; property string big: ""; property string note: ""
                    property alias bigT: bt
                    T { id: bt; text: parent.parent.big; font.family: Theme.display; font.pixelSize: 28; font.weight: Font.Medium; height: 32 }
                    T { anchors.bottom: parent.bottom; width: parent.width; wrapMode: Text.Wrap; text: parent.parent.note; font.pixelSize: 12; maximumLineCount: 3; elide: Text.ElideRight; verticalAlignment: Text.AlignBottom } }
                component Scale: Item { property real at: 0; property var colours: []; width: parent.width; height: 5
                    Row { anchors.fill: parent; Repeater { model: 0; Rectangle { required property int index; width: parent.width / parent.parent.colours.length * 1; height: 5 } } visible: false }
                    Rectangle { anchors.fill: parent; radius: 3; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#4cd964" } GradientStop { position: 0.28; color: "#ffd60a" } GradientStop { position: 0.5; color: "#ff9500" } GradientStop { position: 0.75; color: "#ff3b30" } GradientStop { position: 1; color: "#af52de" } } }
                    Rectangle { width: 9; height: 9; radius: 4.5; y: -2; x: Math.max(0, Math.min(1, parent.at)) * parent.width - 4.5; color: "white"; border.width: 1.5; border.color: Qt.rgba(0, 0, 0, 0.4) } }
                Small { icon: "air"; label: "Air Quality"; tap: false; big: w.aq?.us_aqi !== undefined && w.aq?.us_aqi !== null ? Math.round(w.aq.us_aqi) : "–"; note: w.aq?.us_aqi != null ? W.airNote(w.aq.us_aqi) : "Not available here."
                    T { y: 32; text: w.aq?.us_aqi != null ? W.air(w.aq.us_aqi) : ""; width: parent.width; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Scale { y: 58; visible: w.aq?.us_aqi != null; at: (w.aq?.us_aqi ?? 0) / 300 } }
                Small { id: uvC; icon: "wb_sunny"; label: "UV Index"; onTapped: day.show(0, "uv"); readonly property real v: w.d?.hours[w.d.at]?.uv ?? 0; big: Math.round(v)
                    note: { if (!w.d) return ""; const l = w.d.hours.filter(h => h.t.slice(0, 10) === w.d.now.t.slice(0, 10) && h.t >= w.d.now.t.slice(0, 13) && h.uv >= 3); return l.length ? `Sun protection until ${W.clock(l[l.length - 1].t.slice(0, 11) + String(Math.min(23, +l[l.length - 1].t.slice(11, 13) + 1)).padStart(2, "0") + ":00", w.h24, true)}.` : "Low for the rest of the day."; }
                    T { y: 32; text: W.uv(uvC.v); font.pixelSize: 14; font.weight: Font.DemiBold }
                    Scale { y: 58; at: uvC.v / 11 } }
                Card {
                    width: col.cw; height: Math.max(150, Math.min(172, col.cw)); id: sunC; readonly property var y0: w.d?.days[0] ?? null
                    readonly property bool up: !!w.d && !!y0 && w.d.now.t >= y0.rise && w.d.now.t < y0.set
                    icon: up ? "wb_twilight" : "wb_sunny"; label: up ? "Sunset" : "Sunrise"
                    function m(s) { return +s.slice(11, 13) * 60 + +s.slice(14, 16); }
                    readonly property real noon: y0 ? (m(y0.rise) + m(y0.set)) / 2 : 720
                    readonly property real half: y0 ? (m(y0.set) - m(y0.rise)) / 2 : 360
                    function h(t) { return Math.cos((t - noon) / 720 * Math.PI); }
                    readonly property real edge: Math.cos(half / 720 * Math.PI)
                    T { text: sunC.y0 ? W.clock(sunC.up ? sunC.y0.set : w.d.now.t < sunC.y0.rise ? sunC.y0.rise : (w.d.days[1] ?? sunC.y0).rise, w.h24) : ""; font.family: Theme.display; font.pixelSize: 24; font.weight: Font.Medium; height: 32 }
                    Item {
                        id: arc
                        y: 38; width: parent.width; height: 52
                        readonly property real t: w.d ? sunC.m(w.d.now.t) : 0
                        function py(t) { return 4 + (1 - (sunC.h(t) + 1) / 2) * (height - 8); }
                        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                            ShapePath { strokeColor: w.ink3; strokeWidth: 2.5; fillColor: "transparent"; PathPolyline { path: { const o = []; for (let i = 0; i <= 48; i++) o.push(Qt.point(i / 48 * arc.width, arc.py(i * 30))); return o; } } } }
                        Rectangle { width: parent.width; height: 1; y: 4 + (1 - (sunC.edge + 1) / 2) * (arc.height - 8); color: w.line }
                        Rectangle { width: 12; height: 12; radius: 6; x: arc.t / 1440 * arc.width - 6; y: arc.py(arc.t) - 6; color: sunC.up ? "#ffcc33" : w.onDark ? "#aab4c8" : "#5b6472"; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.7) }
                    }
                    T { anchors.bottom: parent.bottom; text: sunC.y0 ? (sunC.up ? "Sunrise: " + W.clock(sunC.y0.rise, w.h24) : "Sunset: " + W.clock(sunC.y0.set, w.h24)) : ""; font.pixelSize: 12 }
                }
                Card {
                    width: col.cw; height: Math.max(150, Math.min(172, col.cw)); icon: "air"; label: "Wind"; tap: true; onTapped: day.show(0, "wind")
                    Item {
                        id: dial
                        readonly property real s: Math.min(parent.width, parent.height) - 2; width: s; height: s; anchors.centerIn: parent
                        Repeater { model: 60; Rectangle { required property int index; x: dial.s / 2 - 0.5; y: 0; width: 1.2; height: index % 15 ? 5 : 8; color: index % 15 ? w.ink3 : w.ink; transform: Rotation { origin.x: 0.6; origin.y: dial.s / 2; angle: index * 6 } } }
                        Repeater { model: ["N", "E", "S", "W"]; T { required property string modelData; required property int index; readonly property real a: index * Math.PI / 2; x: dial.s / 2 + Math.sin(a) * (dial.s / 2 - 17) - width / 2; y: dial.s / 2 - Math.cos(a) * (dial.s / 2 - 17) - height / 2; text: modelData; font.pixelSize: 11; font.weight: Font.Bold; color: w.ink2 } }
                        Item { anchors.fill: parent; rotation: (w.d?.now.dir ?? 0) + 180; Behavior on rotation { RotationAnimation { duration: Theme.still ? 0 : 700; direction: RotationAnimation.Shortest; easing.type: Easing.OutBack } }
                            Rectangle { x: dial.s / 2 - 1.2; y: 4; width: 2.4; height: dial.s / 2 - 28; radius: 1; color: w.ink } Rectangle { x: dial.s / 2 - 1.2; y: dial.s / 2 + 24; width: 2.4; height: dial.s / 2 - 34; radius: 1; color: w.ink }
                            Rectangle { x: dial.s / 2 - 4; y: dial.s - 12; width: 8; height: 8; radius: 4; color: "transparent"; border.width: 2; border.color: w.ink }
                            Shape { x: dial.s / 2 - 6; y: 0; width: 12; height: 11; preferredRendererType: Shape.CurveRenderer; ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: w.ink; startX: 6; startY: 0; PathLine { x: 12; y: 11 } PathLine { x: 6; y: 8 } PathLine { x: 0; y: 11 } PathLine { x: 6; y: 0 } } } }
                        Column { anchors.centerIn: parent; T { anchors.horizontalCenter: parent.horizontalCenter; text: w.d ? W.speed(w.d.now.wind, w.f) : ""; font.family: Theme.display; font.pixelSize: 20; font.weight: Font.DemiBold; height: 22 } T { anchors.horizontalCenter: parent.horizontalCenter; text: W.speedUnit(w.f); font.pixelSize: 10; color: w.ink2; height: 12 } }
                    }
                }
                Small { icon: "water_drop"; label: "Rain"; onTapped: day.show(0, "rain"); readonly property var next: w.d?.days.slice(1).find(x => x.rain >= 0.5) ?? null; big: w.d ? W.rain(w.d.days[0].rain, w.f) : ""; note: w.d ? (next ? `Next: ${W.rain(next.rain, w.f)} on ${W.weekday(next.d, true)}.` : `None expected in the next ${w.d.days.length - 1} days.`) : ""; T { y: 32; text: "today"; font.pixelSize: 14; font.weight: Font.DemiBold } }
                Small { icon: "device_thermostat"; label: "Feels Like"; onTapped: day.show(0, "feels"); big: w.d ? W.temp(w.d.now.feels, w.f) + "°" : ""; note: { if (!w.d) return ""; const x = w.d.now.feels - w.d.now.temp; return Math.abs(x) < 1.5 ? "Similar to the actual temperature." : x > 0 ? (w.d.now.hum > 55 ? "Humidity makes it feel warmer." : "Warmer than it is.") : "Wind makes it feel cooler."; } }
                Small { icon: "humidity_percentage"; label: "Humidity"; onTapped: day.show(0, "hum"); big: w.d ? w.d.now.hum + "%" : ""; note: w.d ? `The dew point is ${W.temp(w.d.hours[w.d.at].dew, w.f)}° right now.` : "" }
                Small { icon: "visibility"; label: "Visibility"; tap: false; readonly property var v: w.d?.hours[w.d.at]?.vis ?? null; big: v === null ? "–" : w.f ? Math.min(20, Math.round(v / 1609)) + " mi" : v >= 1000 ? Math.min(30, Math.round(v / 1000)) + " km" : Math.round(v) + " m"; note: v === null ? "" : v >= 15000 ? "Perfectly clear view." : v >= 6000 ? "Clear view." : v >= 1000 ? "Hazy." : "Fog. Drive carefully." }
                Small { icon: "speed"; label: "Pressure"; onTapped: day.show(0, "press"); big: w.d ? Math.round(w.d.now.press).toLocaleString(Qt.locale("en_US"), "f", 0) : ""; readonly property real ch: w.d ? w.d.now.press - (w.d.hours[w.d.at - 3]?.press ?? w.d.now.press) : 0; note: Math.abs(ch) < 0.8 ? "Steady." : ch > 0 ? "Rising: often calmer weather." : "Falling: often wind or rain."; T { y: 32; text: "hPa"; font.pixelSize: 14; font.weight: Font.DemiBold } }
                Small { icon: "history"; label: "Averages"; tap: false; visible: !!w.d?.before; readonly property real more: w.d?.before ? w.d.days[0].hi - w.d.before.hi : 0; big: (more > 0 ? "+" : "") + Math.round(w.f ? more * 1.8 : more) + "°"; note: w.d?.before ? `Yesterday reached ${W.temp(w.d.before.hi, w.f)}°, today ${W.temp(w.d.days[0].hi, w.f)}°.` : ""; T { y: 32; width: parent.width; text: "than yesterday"; font.pixelSize: 14; font.weight: Font.DemiBold } }
            }
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: w.ink3; font.pixelSize: 11; text: "Weather data by Open-Meteo.com (CC BY 4.0)  ·  Outlines: Natural Earth" }
        }
    }
    ScrollBar { flick: flick; visible: flick.visible }
    Column {
        visible: w.view === "place" && !w.d; anchors.centerIn: parent; anchors.horizontalCenterOffset: w.side / 2; spacing: 8
        Sym { anchors.horizontalCenter: parent.horizontalCenter; text: w.offline ? "cloud_off" : "partly_cloudy_day"; size: 48; color: w.ink3; fill: 1 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: w.offline ? "No connection" : "Loading the weather…"; color: w.ink2; font.pixelSize: 15 }
        Btn { visible: w.offline; anchors.horizontalCenter: parent.horizontalCenter; text: "Try Again"; onClicked: { w.locate(true); w.all(true); } }
    }

    // ── maps ──
    WxMapView { id: map; x: w.side; width: parent.width - x; height: parent.height; visible: w.view === "map"; active: visible; w_: w }

    // ── toolbar ──
    Row {
        z: 5; x: w.side + (w.side ? 14 : 90); y: 10; spacing: 8
        Behavior on x { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Group { visible: w.narrow; IconBtn { icon: "side_navigation"; tip: "Places"; ink: w.ink; onClicked: w.peek = !w.peek } }
        Btn { visible: w.found !== null && w.view === "place"; text: "Back"; onClicked: w.found = null }
    }
    Row {
        z: 5; anchors { right: parent.right; rightMargin: 14 } y: 10; spacing: 8
        Btn { visible: w.found !== null && w.view === "place"; primary: true; text: "Add"; onClicked: w.add(w.found) }
        Segmented { anchors.verticalCenter: parent.verticalCenter; Rectangle { z: -1; anchors.fill: parent; radius: 14; visible: w.onDark && !Theme.dark && w.view === "place"; color: Qt.rgba(1, 1, 1, 0.45) } options: [{ value: "place", icon: "partly_cloudy_day", tip: "Forecast" }, { value: "map", icon: "map", tip: "Maps" }]; value: w.view; onPicked: v => { w.view = v; } }
    }
    onViewChanged: if (view === "map" && place) map.go(place)
    onPlaceChanged: if (place) { mini.go(place); if (view === "map") map.go(place); }
    WxDay { id: day; w_: w }
}
