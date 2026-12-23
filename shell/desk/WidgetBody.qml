import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.UPower
import qs.services
import qs.widgets
import qs.clock

// What a widget shows (no glass of its own: used by the desktop, the drag ghost and the gallery).
Item {
    id: w
    property string uid: ""
    property string type: "clock"
    property string size: "s"
    property var cfg: ({})
    property bool live: true                 // false in the gallery: no typing, no sampling
    signal store(string key, var value)
    readonly property bool wide: size !== "s"

    Loader {
        anchors.fill: parent
        sourceComponent: w.size === "e" && ({ calendar: xCalendar, weather: xWeather, system: xSystem })[w.type] || ({ clock: cClock, digital: cDigital, world: cWorld, calendar: cCalendar, weather: cWeather, music: cMusic, system: cSystem,
            battery: cBattery, notes: cNotes, reminders: cReminders, photo: cPhoto, stocks: cStocks, app: cApp, screentime: cTime })[w.type]
    }
    component WTxt: Txt { color: Desk.ink; style: Desk.clear ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.22) }
    component WSym: Sym { color: Desk.ink }
    component Title: WTxt { font.pixelSize: 12; font.weight: Font.Bold; color: Desk.ink2 }

    // ── analog clock ──
    component Hand: Item {
        id: hand
        property real len: 0.3
        property real thick: 0.04
        property color c: Desk.ink
        anchors.fill: parent
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * (0.5 - hand.len); width: Math.max(1.5, parent.width * hand.thick); height: parent.height * (hand.len + 0.04); radius: width / 2; color: hand.c; antialiasing: true }
    }
    component Dial: Item {
        id: dial
        property date t
        property bool seconds: false
        Rectangle { anchors.fill: parent; radius: width / 2; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.55) }
        Repeater {
            model: 12
            Item {
                required property int index
                anchors.fill: parent; rotation: index * 30
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: dial.width * 0.045; width: dial.width * 0.02; height: dial.width * (parent.index % 3 ? 0.05 : 0.09); radius: width / 2; color: parent.index % 3 ? Desk.ink2 : Desk.ink }
            }
        }
        Hand { len: 0.24; thick: 0.045; rotation: (dial.t.getHours() % 12) * 30 + dial.t.getMinutes() / 2 }
        Hand { len: 0.38; thick: 0.035; rotation: dial.t.getMinutes() * 6 }
        Hand { visible: dial.seconds; len: 0.40; thick: 0.012; c: Theme.orange; rotation: dial.t.getSeconds() * 6 }
        Rectangle { anchors.centerIn: parent; width: dial.width * 0.06; height: width; radius: width / 2; color: dial.seconds ? Theme.orange : Desk.ink }
    }
    Component {
        id: cClock
        Item {
            SystemClock { id: sc; precision: w.live && !Windows.fullscreen && !Shell.locked ? SystemClock.Seconds : SystemClock.Minutes }
            Dial { anchors.fill: parent; anchors.margins: 12; t: sc.date; seconds: w.live }
        }
    }
    // ── digital clock faces ──
    Component {
        id: cDigital
        Fit {
            readonly property bool ticks: w.cfg.secs === true && Clocks.info(face).secs === true
            SystemClock { id: dc; enabled: w.live; precision: parent.ticks && !Windows.fullscreen && !Shell.locked ? SystemClock.Seconds : SystemClock.Minutes }
            face: w.cfg.face ?? "classic"
            t: w.live ? Clocks.parts(dc.date) : Clocks.sample
            secs: ticks && w.live
            motion: w.live
            ink: Desk.ink; shadow: Desk.clear
            family: Prefs.clockFont; weight: Prefs.clockWeight
            margin: w.size === "s" ? 13 : 18
        }
    }
    Component {
        id: cWorld
        Row {
            id: wr
            SystemClock { id: wc; precision: SystemClock.Minutes }
            leftPadding: 14; topPadding: 20; spacing: 10
            Repeater {
                model: w.cfg.cities ?? [["London", "Europe/London"], ["New York", "America/New_York"], ["Tokyo", "Asia/Tokyo"], ["Sydney", "Australia/Sydney"]]
                Column {
                    id: city
                    required property var modelData
                    property int off: 0              // minutes from UTC, from the system's time zone data
                    spacing: 5
                    readonly property date local: new Date(wc.date.getTime() + (off + wc.date.getTimezoneOffset()) * 60000)
                    CommandOnce { command: ["env", "TZ=" + city.modelData[1], "date", "+%z"]; onOut: t => city.off = (t[0] === "-" ? -1 : 1) * (Number(t.slice(1, 3)) * 60 + Number(t.slice(3, 5))) }
                    Dial { width: 70; height: 70; t: city.local }
                    WTxt { width: 70; horizontalAlignment: Text.AlignHCenter; text: city.modelData[0]; font.pixelSize: 11; font.weight: Font.DemiBold }
                    WTxt { width: 70; horizontalAlignment: Text.AlignHCenter; text: Qt.formatTime(city.local, Prefs.clock24h ? "HH:mm" : "h:mm AP"); font.pixelSize: 11; color: Desk.ink2 }
                }
            }
        }
    }
    Component { id: cStocks; StocksBody { w_: w } }
    Component { id: cApp; AppBody { w_: w } }
    Component { id: cTime; TimeBody { w_: w } }
    // a click opens the app behind the widget
    TapHandler {
        enabled: w.live && ["weather", "calendar", "system"].includes(w.type)
        onTapped: w.type === "weather" ? Weather.open() : Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", w.type === "system" ? "monitor" : "calendar"])
    }
    // ── calendar ──
    Component {
        id: cCalendar
        Item {
            MiniCalendar { id: mc; ink: Desk.ink; ink2: Desk.ink2; ink3: Desk.ink3; x: w.wide ? 186 : 11; y: 9; cell: 19.6; height: implicitHeight; width: implicitWidth }
            Column {
                visible: w.wide
                x: 16; y: 14
                WTxt { text: Qt.formatDate(mc.today, "dddd").toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; color: Desk.clear ? Desk.ink : Theme.red }
                WTxt { text: mc.today.getDate(); font.family: Theme.display; font.pixelSize: 52; font.weight: Font.Medium }
                WTxt { text: Qt.formatDate(mc.today, "MMMM yyyy"); color: Desk.ink2 }
            }
        }
    }
    // ── weather ──
    Component {
        id: cWeather
        Item {
            Column {
                x: 16; y: 13
                WTxt { width: w.wide ? 170 : 128; text: Weather.location || "Weather"; font.weight: Font.DemiBold; font.pixelSize: 14 }
                WTxt { text: Weather.temp + "°"; font.family: Theme.display; font.pixelSize: 40; font.weight: Font.Light }
            }
            WSym { x: w.wide ? parent.width - 40 : 16; y: w.wide ? 14 : 84; text: Weather.currentIcon; size: 24; fill: 1; color: ["sunny", "partly_cloudy_day"].includes(Weather.currentIcon) ? "#ffd426" : Desk.ink }
            WTxt { visible: w.wide; anchors.right: parent.right; anchors.rightMargin: 16; y: 42; text: Weather.desc; font.pixelSize: 12; font.weight: Font.Medium; width: 150; horizontalAlignment: Text.AlignRight }
            WTxt { visible: w.wide; anchors.right: parent.right; anchors.rightMargin: 16; y: 58; text: "H:" + Weather.high + "°  L:" + Weather.low + "°"; font.pixelSize: 12; color: Desk.ink2 }
            Column {
                visible: !w.wide
                x: 16; y: 110
                WTxt { width: 130; text: Weather.desc; font.pixelSize: 12; font.weight: Font.Medium }
                WTxt { text: "H:" + Weather.high + "°  L:" + Weather.low + "°"; font.pixelSize: 12; color: Desk.ink2 }
            }
            Row {
                visible: w.wide
                x: 16; y: 86; width: parent.width - 32
                Repeater {
                    model: { const h = new Date().getHours(), l = Weather.hourly, i = l.findIndex(x => Number(x.time.slice(0, 2)) + 3 > h); return [...l.slice(Math.max(0, i)), ...l.slice(0, Math.max(0, i))].slice(0, 6); }
                    Column {
                        required property var modelData
                        required property int index
                        readonly property int hh: Number(modelData.time.slice(0, 2))
                        width: (w.width - 32) / 6; spacing: 3
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.index === 0 ? "Now" : Prefs.clock24h ? parent.modelData.time.slice(0, 2) : (parent.hh % 12 || 12) + (parent.hh < 12 ? " AM" : " PM"); font.pixelSize: 11; color: Desk.ink2; font.weight: Font.DemiBold }
                        WSym { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.icon(parent.modelData.code, parent.hh < 6 || parent.hh >= 20); size: 18; fill: 1; color: text === "sunny" || text === "partly_cloudy_day" ? "#ffd426" : Desk.ink }
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.temp + "°"; font.weight: Font.DemiBold; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
    // ── extra large (700 × 340) ──
    Component {
        id: xCalendar
        Item {
            id: xc
            property var events: w.live ? [] : [{ title: "Team lunch", start: Date.now() + 36e5, end: Date.now() + 72e5, color: "#ff9f0a", place: "Garden Café" }, { title: "Dentist", start: Date.now() + 26 * 36e5, end: Date.now() + 27 * 36e5, color: "#0a84ff", place: "" }]
            readonly property var soon: events.filter(e => e.end > mc.today.getTime()).slice(0, 5)
            MiniCalendar {
                id: mc
                x: 24; y: 24; cell: 39; width: implicitWidth; height: implicitHeight; ink: Desk.ink; ink2: Desk.ink2; ink3: Desk.ink3
                marks: { const o = {}; for (const e of xc.events) { const d = new Date(e.start); if (d.getMonth() === month && d.getFullYear() === year && !o[d.getDate()]) o[d.getDate()] = e.color; } return o; }
            }
            CommandOnce { id: ag; command: [Quickshell.env("HOME") + "/.local/bin/rice-suite", "calendar", "--agenda", "31"]; running: w.live; onOut: t => { try { xc.events = JSON.parse(t); } catch (e) {} } }
            Timer { interval: 300000; repeat: true; running: w.live && !Windows.fullscreen && !Shell.locked; onTriggered: ag.running = true }
            Rectangle { x: 322; y: 26; width: 1; height: parent.height - 52; color: Desk.ink3; opacity: 0.4 }
            Column {
                x: 346; y: 22; width: parent.width - 370; spacing: 0
                WTxt { text: Qt.formatDate(mc.today, "dddd").toUpperCase(); font.pixelSize: 12; font.weight: Font.Bold; color: Desk.clear ? Desk.ink : Theme.red }
                WTxt { text: Qt.formatDate(mc.today, "d MMMM"); font.family: Theme.display; font.pixelSize: 34; font.weight: Font.Medium }
                Item { width: 1; height: 12 }
                Repeater {
                    model: xc.soon
                    Item {
                        id: ev
                        required property var modelData
                        readonly property date d: new Date(modelData.start)
                        readonly property string day: { const a = new Date(d); a.setHours(0, 0, 0, 0); const b = new Date(mc.today); b.setHours(0, 0, 0, 0); const n = Math.round((a - b) / 864e5); return n <= 0 ? "Today" : n === 1 ? "Tomorrow" : Qt.formatDate(d, "ddd d MMM"); }
                        width: parent.width; height: 42
                        Rectangle { y: 3; width: 4; height: 32; radius: 2; color: ev.modelData.color || Theme.accent }
                        WTxt { x: 14; width: parent.width - 14; text: ev.modelData.title; font.weight: Font.DemiBold }
                        WTxt { x: 14; y: 18; width: parent.width - 14; font.pixelSize: 12; color: Desk.ink2; text: ev.day + (ev.modelData.allDay ? "" : "  " + Qt.formatTime(ev.d, Prefs.clock24h ? "HH:mm" : "h:mm AP")) + (ev.modelData.place ? "  ·  " + ev.modelData.place : "") }
                    }
                }
                WTxt { visible: xc.soon.length === 0; text: "Nothing planned"; color: Desk.ink2 }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; enabled: false }
        }
    }
    Component {
        id: xWeather
        Item {
            id: xw
            readonly property var hours: Weather.hourly
            readonly property var temps: hours.map(h => Number(h.temp))
            readonly property real lo: Math.min(...temps, 99); readonly property real hi: Math.max(...temps, -99)
            readonly property real dlo: Math.min(...Weather.days.map(d => d.low), 99); readonly property real dhi: Math.max(...Weather.days.map(d => d.high), -99)
            Column {
                x: 24; y: 20
                WTxt { width: 220; text: Weather.location || "Weather"; font.weight: Font.DemiBold; font.pixelSize: 17 }
                WTxt { text: Weather.temp + "°"; font.family: Theme.display; font.pixelSize: 64; font.weight: Font.Thin; height: 68 }
            }
            WSym { x: 156; y: 62; text: Weather.currentIcon; size: 42; fill: 1; color: text === "sunny" || text === "partly_cloudy_day" ? "#ffd426" : Desk.ink }
            WTxt { x: 24; y: 116; width: 300; text: Weather.desc + "   H:" + Weather.high + "°  L:" + Weather.low + "°"; font.weight: Font.Medium }
            // little facts
            Grid {
                x: 356; y: 24; columns: 2; columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: [["thermostat", "Feels like", Weather.feels + "°"], ["humidity_percentage", "Humidity", Weather.humidity + "%"], ["air", "Wind", Weather.wind], ["wb_twilight", "Sunset", Weather.sun[1]]]
                    Rectangle {
                        required property var modelData
                        width: 154; height: 50; radius: 14; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.05)
                        WSym { x: 12; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[0]; size: 22; color: Desk.ink2 }
                        WTxt { x: 44; y: 8; text: parent.modelData[1]; font.pixelSize: 11; color: Desk.ink2 }
                        WTxt { x: 44; y: 23; text: parent.modelData[2]; font.weight: Font.DemiBold; font.pixelSize: 14 }
                    }
                }
            }
            // the day as a line
            Item {
                id: day
                x: 24; y: 158; width: 316; height: 158
                readonly property real sx: width / Math.max(1, xw.temps.length)
                function ty(t: real): real { return 34 + 44 * (1 - (t - xw.lo) / Math.max(1, xw.hi - xw.lo)); }
                Canvas {
                    anchors.fill: parent
                    readonly property var d: [xw.temps, Desk.ink]
                    onDChanged: requestPaint(); onAvailableChanged: requestPaint()
                    onPaint: { const g = getContext("2d"), t = xw.temps; g.reset(); if (t.length < 2) return; g.lineWidth = 2.5; g.lineCap = g.lineJoin = "round"; const l = g.createLinearGradient(0, 34, 0, 80); l.addColorStop(0, "#ffb340"); l.addColorStop(1, "#5ac8fa"); g.strokeStyle = l; g.beginPath(); const p = t.map((v, i) => [day.sx * (i + 0.5), day.ty(v)]); g.moveTo(p[0][0], p[0][1]); for (let i = 1; i < p.length; i++) { const m = (p[i - 1][0] + p[i][0]) / 2; g.bezierCurveTo(m, p[i - 1][1], m, p[i][1], p[i][0], p[i][1]); } g.stroke(); }
                }
                Repeater {
                    model: xw.hours
                    Item {
                        required property var modelData
                        required property int index
                        readonly property int hh: Number(modelData.time.slice(0, 2))
                        x: day.sx * index; width: day.sx; height: day.height
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; y: day.ty(Number(parent.modelData.temp)) - 21; text: parent.modelData.temp + "°"; font.pixelSize: 11; font.weight: Font.DemiBold }
                        WSym { anchors.horizontalCenter: parent.horizontalCenter; y: 102; text: Weather.icon(parent.modelData.code, parent.hh < 6 || parent.hh >= 20); size: 19; fill: 1; color: text === "sunny" || text === "partly_cloudy_day" ? "#ffd426" : Desk.ink }
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; y: 130; text: Prefs.clock24h ? parent.modelData.time.slice(0, 2) : (parent.hh % 12 || 12) + (parent.hh < 12 ? "a" : "p"); font.pixelSize: 11; color: Desk.ink2 }
                    }
                }
            }
            // the next days, each on the same scale
            Column {
                x: 356; y: 168; width: 320; spacing: 0
                Repeater {
                    model: Weather.days
                    Item {
                        id: dy
                        required property var modelData
                        required property int index
                        width: parent.width; height: 46
                        Rectangle { width: parent.width; height: 1; color: Desk.ink3; opacity: 0.35 }
                        WTxt { anchors.verticalCenter: parent.verticalCenter; width: 60; text: dy.index === 0 ? "Today" : Qt.formatDate(new Date(dy.modelData.date + "T12:00"), "ddd"); font.weight: Font.DemiBold }
                        WSym { x: 64; anchors.verticalCenter: parent.verticalCenter; text: Weather.icon(dy.modelData.code, false); size: 20; fill: 1; color: text === "sunny" || text === "partly_cloudy_day" ? "#ffd426" : Desk.ink }
                        WTxt { visible: dy.modelData.rain >= 20; x: 90; anchors.verticalCenter: parent.verticalCenter; text: dy.modelData.rain + "%"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#64d2ff" }
                        WTxt { x: 128; anchors.verticalCenter: parent.verticalCenter; width: 30; horizontalAlignment: Text.AlignRight; text: dy.modelData.low + "°"; color: Desk.ink2 }
                        Rectangle {
                            x: 168; anchors.verticalCenter: parent.verticalCenter; width: 112; height: 5; radius: 2.5; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.1)
                            readonly property real u: width / Math.max(1, xw.dhi - xw.dlo)
                            Rectangle { x: (dy.modelData.low - xw.dlo) * parent.u; width: Math.max(5, (dy.modelData.high - dy.modelData.low) * parent.u); height: 5; radius: 2.5; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#5ac8fa" } GradientStop { position: 1; color: "#ffb340" } } }
                        }
                        WTxt { x: 288; anchors.verticalCenter: parent.verticalCenter; width: 32; text: dy.modelData.high + "°"; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
    Component {
        id: xSystem
        Item {
            Component.onCompleted: if (w.live) Stats.users++
            Component.onDestruction: if (w.live) Stats.users--
            component Graph: Item {
                id: gr
                property int k: 0
                property string name
                property string now
                property color c
                width: 416; height: 140
                readonly property var pts: w.live ? Stats.past.map(p => p[k]) : Array.from({ length: 60 }, (_, i) => 0.35 + 0.2 * Math.sin(i / 5 + k * 2) + 0.05 * Math.sin(i * 1.7))
                onPtsChanged: plot.requestPaint()
                WTxt { text: gr.name; font.weight: Font.DemiBold }
                WTxt { anchors.right: parent.right; text: gr.now; font.weight: Font.DemiBold; color: gr.c; font.features: ({ "tnum": 1 }) }
                Rectangle { y: 24; width: parent.width; height: parent.height - 24; radius: 14; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05) }
                Canvas {
                    id: plot
                    y: 24; width: parent.width; height: parent.height - 24; onAvailableChanged: requestPaint()
                    onPaint: { const g = getContext("2d"), p = gr.pts, n = p.length; g.reset(); if (n < 2) return; const X = i => 8 + (width - 16) * (60 - n + i) / 59, Y = v => height - 8 - (height - 16) * Math.min(1, v); g.lineJoin = g.lineCap = "round"; g.beginPath(); g.moveTo(X(0), Y(p[0])); for (let i = 1; i < n; i++) g.lineTo(X(i), Y(p[i])); g.strokeStyle = gr.c; g.lineWidth = 2; g.stroke(); g.lineTo(X(n - 1), height - 8); g.lineTo(X(0), height - 8); g.closePath(); const l = g.createLinearGradient(0, 0, 0, height); l.addColorStop(0, Qt.alpha(gr.c, 0.42)); l.addColorStop(1, Qt.alpha(gr.c, 0.03)); g.fillStyle = l; g.fill(); }
                }
            }
            Column {
                x: 24; y: 20; spacing: 16
                Graph { k: 0; name: "CPU"; now: Math.round(Stats.cpu * 100) + "%"; c: Theme.green }
                Graph { k: 1; name: "Memory"; now: Stats.memText; c: Theme.orange }
            }
            Column {
                x: 486; y: 34; width: 190; spacing: 26
                Repeater {
                    model: [{ v: Stats.disk, c: "#0a84ff", s: "hard_drive", n: "Disk", t: Stats.diskText }, { v: Math.min(1, Stats.temp / 95), c: Theme.red, s: "device_thermostat", n: "CPU Temperature", t: Stats.temp ? Stats.temp + "°" : "–" }]
                    Column {
                        required property var modelData
                        width: 190; spacing: 6
                        Ring { anchors.horizontalCenter: parent.horizontalCenter; width: 86; height: 86; line: 9; value: w.live ? parent.modelData.v : 0.4; c: parent.modelData.c; sym: parent.modelData.s }
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.n; font.weight: Font.DemiBold; font.pixelSize: 12 }
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.t; font.pixelSize: 12; color: Desk.ink2 }
                    }
                }
            }
        }
    }
    // ── music ──
    Component {
        id: cMusic
        Item { NowPlaying { ink: Desk.ink; ink2: Desk.ink2; ink3: Desk.ink3; inkFill: Desk.clear ? Qt.rgba(1, 1, 1, 0.2) : Theme.fill; x: 16; y: 14; width: parent.width - 32; height: parent.height - 28 } }
    }
    // ── system rings ──
    component Ring: Item {
        id: ring
        property real value: 0
        property color c: Theme.accent
        property string sym: ""
        property string label: ""
        property real line: 7
        property real shown: value
        Behavior on shown { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
        onShownChanged: cv.requestPaint()
        onCChanged: cv.requestPaint()
        Canvas {
            id: cv
            anchors.fill: parent
            onPaint: {
                const g = getContext("2d"), r = width / 2 - ring.line / 2;
                g.reset(); g.lineWidth = ring.line; g.lineCap = "round";
                g.strokeStyle = Qt.rgba(ring.c.r, ring.c.g, ring.c.b, 0.24); g.beginPath(); g.arc(width / 2, height / 2, r, 0, 2 * Math.PI); g.stroke();
                if (ring.shown > 0.005) { g.strokeStyle = ring.c; g.beginPath(); g.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, ring.shown)); g.stroke(); }
            }
        }
        WSym { anchors.centerIn: parent; text: ring.sym; size: Math.round(ring.width * 0.36); fill: 1 }
    }
    Component {
        id: cSystem
        Item {
            Component.onCompleted: if (w.live) Stats.users++
            Component.onDestruction: if (w.live) Stats.users--
            readonly property var rows: [
                { v: w.live ? Stats.cpu : 0.3, c: Theme.green, s: "memory", n: "CPU", t: Math.round(Stats.cpu * 100) + "%" },
                { v: w.live ? Stats.mem : 0.5, c: Theme.orange, s: "memory_alt", n: "Memory", t: Stats.memText },
                { v: w.live ? Stats.disk : 0.2, c: "#0a84ff", s: "hard_drive", n: "Disk", t: Stats.diskText },
                { v: w.live ? Math.min(1, Stats.temp / 95) : 0.45, c: Theme.red, s: "device_thermostat", n: "CPU Temp", t: Stats.temp ? Stats.temp + "°" : "–" }]
            Grid {
                anchors.centerIn: parent
                columns: w.wide ? 4 : 2; spacing: w.wide ? 14 : 10
                Repeater {
                    model: 4
                    Column {
                        required property int index
                        readonly property var d: parent.parent.rows[index]
                        spacing: 4
                        Ring { width: w.wide ? 64 : 62; height: width; value: parent.d.v; c: parent.d.c; sym: parent.d.s; anchors.horizontalCenter: parent.horizontalCenter }
                        WTxt { visible: w.wide; width: 66; horizontalAlignment: Text.AlignHCenter; text: parent.d.n; font.pixelSize: 11; font.weight: Font.DemiBold }
                        WTxt { visible: w.wide; width: 66; horizontalAlignment: Text.AlignHCenter; text: parent.d.t; font.pixelSize: 11; color: Desk.ink2 }
                    }
                }
            }
        }
    }
    // ── batteries: this computer (if it has one) + Bluetooth devices ──
    Component {
        id: cBattery
        Item {
            readonly property var devs: {
                const out = [];
                if (UPower.displayDevice?.isLaptopBattery) out.push({ n: "Computer", v: UPower.displayDevice.percentage, s: "laptop_mac" });
                for (const d of Bt.connected) out.push({ n: d.name, v: d.batteryAvailable ? d.battery : -1, s: Bt.icon(d) });
                return out.slice(0, w.wide ? 4 : 4);
            }
            WTxt { visible: parent.devs.length === 0; anchors.centerIn: parent; width: parent.width - 30; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "No devices connected"; color: Desk.ink2 }
            Grid {
                anchors.centerIn: parent
                columns: w.wide ? 4 : 2; spacing: w.wide ? 14 : 10
                Repeater {
                    model: parent.parent.devs
                    Column {
                        required property var modelData
                        spacing: 4
                        Ring { width: w.wide ? 64 : 62; height: width; value: Math.max(0, parent.modelData.v); c: parent.modelData.v >= 0 && parent.modelData.v < 0.2 ? Theme.red : Theme.green; sym: parent.modelData.s }
                        WTxt { visible: w.wide; width: 64; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.v < 0 ? "–" : Math.round(parent.modelData.v * 100) + "%"; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
    // ── notes ──
    Component {
        id: cNotes
        Item {
            Row { x: 14; y: 11; spacing: 5; WSym { text: "sticky_note_2"; size: 15; fill: 1; color: Theme.yellow } Title { text: "Notes"; color: Desk.clear ? Desk.ink : Theme.yellow } }
            Flickable {
                id: noteFlick
                x: 14; y: 32; width: parent.width - 28; height: parent.height - 42
                contentHeight: te.implicitHeight; clip: true
                TextEdit {
                    id: te
                    width: parent.width
                    height: Math.max(implicitHeight, noteFlick.height)      // a click anywhere on the note starts writing
                    enabled: w.live
                    wrapMode: TextEdit.Wrap
                    color: Desk.ink; font.family: Theme.font; font.pixelSize: 13
                    selectByMouse: true; selectionColor: Theme.accent
                    Component.onCompleted: text = w.cfg.text ?? ""
                    onTextChanged: if (w.live) saveNote.restart()
                    Keys.onEscapePressed: focus = false
                    Timer { id: saveNote; interval: 600; onTriggered: if (te.text !== (w.cfg.text ?? "")) w.store("text", te.text) }
                    Component.onDestruction: if (saveNote.running && w.live) w.store("text", text)
                    WTxt { visible: te.text === ""; text: "Click to write…"; color: Desk.ink3 }
                }
            }
        }
    }
    // ── reminders ──
    Component {
        id: cReminders
        Item {
            id: rem
            readonly property var items: w.live ? Reminders.open : ["Buy milk", "Call home", "Water plants"].map((t, i) => ({ id: "" + i, title: t, due: 0 }))
            readonly property bool ready: w.live && Reminders.loaded
            onReadyChanged: if (ready && w.cfg?.items?.length) { Reminders.adopt(w.cfg.items); w.store("items", []); }
            Row { x: 14; y: 11; spacing: 5; WSym { text: "checklist"; size: 15; color: Theme.orange } Title { text: "Reminders"; color: Desk.clear ? Desk.ink : Theme.orange } }
            WTxt { anchors.right: parent.right; anchors.rightMargin: 14; y: 8; text: rem.items.length; font.pixelSize: 18; font.weight: Font.Bold }
            Flickable {
                x: 12; y: 34; width: parent.width - 24; height: parent.height - 66; clip: true
                contentHeight: rc.implicitHeight
                Column {
                    id: rc
                    width: parent.width
                    Repeater {
                        model: rem.items
                        Item {
                            id: ri
                            required property var modelData
                            readonly property string due: modelData.due ? Reminders.due(modelData) : ""
                            property bool done: false
                            width: rc.width; height: due ? 36 : 24
                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Rectangle { y: 5; width: 14; height: 14; radius: 7; color: ri.done || tm.containsMouse ? Theme.orange : "transparent"; border.width: 1.4; border.color: ri.done || tm.containsMouse ? Theme.orange : Desk.ink2; Sym { anchors.centerIn: parent; visible: ri.done; text: "check"; size: 11; color: "white" } }
                            WTxt { x: 21; width: parent.width - 21; height: 24; text: ri.modelData.title; opacity: ri.done ? 0.45 : 1; font.strikeout: ri.done }
                            WTxt { visible: ri.due !== ""; x: 21; y: 19; width: parent.width - 21; font.pixelSize: 11; text: ri.due; color: Reminders.late(ri.modelData) ? Theme.red : Desk.ink2 }
                            Timer { id: gone; interval: 700; onTriggered: if (ri.done) Reminders.complete(ri.modelData.id) }      // a second click within that time takes it back
                            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; enabled: w.live; cursorShape: Qt.PointingHandCursor; onClicked: { ri.done = !ri.done; if (ri.done) gone.restart(); else gone.stop(); } }
                        }
                    }
                }
            }
            TextInput {
                x: 14; width: parent.width - 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                enabled: w.live; clip: true
                color: Desk.ink; font.family: Theme.font; font.pixelSize: 13
                onAccepted: { Reminders.add(text); text = ""; }
                Keys.onEscapePressed: focus = false
                WTxt { visible: parent.text === "" && !parent.activeFocus; text: "+ New Reminder"; color: Desk.ink2 }
            }
        }
    }
    // ── photo ──
    Component {
        id: cPhoto
        ClippingRectangle {
            id: photo
            readonly property var pool: Wall.list
            radius: 26; color: "transparent"
            Image {
                anchors.fill: parent
                source: photo.pool.length ? "file://" + photo.pool[((w.cfg.n ?? 0) + new Date().getDate()) % photo.pool.length] : ""
                sourceSize: w.size === "e" ? Qt.size(1400, 1400) : Qt.size(680, 680); fillMode: Image.PreserveAspectCrop; asynchronous: true
            }
            WTxt { visible: photo.pool.length === 0; anchors.centerIn: parent; text: "Put pictures in ~/Pictures"; font.pixelSize: 11; color: Desk.ink2 }
        }
    }
}
