import QtQuick
import QtQuick.Shapes
import Kit
Frame {
    id: w
    width: 760; height: 560; minimumWidth: 600; minimumHeight: 440
    title: "Clock"
    property string tab: Os.setting("tab", "world")
    onTabChanged: { Os.setSetting("tab", tab); }
    readonly property bool h24: Os.prefs.clock24h ?? false
    property date now: new Date()
    readonly property color hot: "#ff9f0a"
    Timer { interval: 1000 - (Date.now() % 1000) + 5; running: true; repeat: true; triggeredOnStart: true; onTriggered: { w.now = new Date(); interval = 1000 - (Date.now() % 1000) + 5; } }
    ClockStore { id: st }
    Component.onCompleted: { if (Sys.args[0]) go(Sys.args); if (st.alarms.some(a => a.on) || st.timers.some(t => t.end)) st.ensureRinger(); }
    function go(a) { if (["world", "alarms", "stopwatch", "timers"].includes(a[0])) tab = a[0]; else if (a[0] === "--timer") { tab = "timers"; start({ label: a[2] ?? "", length: parseInt(a[1]) * 1000 }); } }
    Connections { target: Os; function onCommand(a) { w.go(a); } }
    function two(n) { return String(n).padStart(2, "0"); }
    function hm(h, m) { return h24 ? `${two(h)}:${two(m)}` : `${h % 12 || 12}:${two(m)}`; }
    function ap(h) { return h24 ? "" : h < 12 ? "AM" : "PM"; }
    function dur(ms, cs) { const t = Math.max(0, cs ? Math.floor(ms / 10) / 100 : Math.ceil(ms / 1000)), h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = t % 60; return (h ? h + ":" : "") + two(m) + ":" + (cs ? s.toFixed(2).padStart(5, "0") : two(s)); }
    Shortcut { sequence: "Ctrl+1"; onActivated: w.tab = "world" }
    Shortcut { sequence: "Ctrl+2"; onActivated: w.tab = "alarms" }
    Shortcut { sequence: "Ctrl+3"; onActivated: w.tab = "stopwatch" }
    Shortcut { sequence: "Ctrl+4"; onActivated: w.tab = "timers" }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.add() }
    Shortcut { sequence: "Space"; enabled: w.tab === "stopwatch" && !es.open; onActivated: sw.toggle() }
    Shortcut { sequence: "L"; enabled: w.tab === "stopwatch" && sw.running && !es.open; onActivated: sw.lap() }
    function add() { if (tab === "world") zs.show(); else if (tab === "alarms") es.edit({ h: now.getHours(), m: 0, label: "", days: [], on: true, sound: "alarm-clock-elapsed", snooze: true }); else if (tab === "timers") ts.open = true; }

    Segmented { anchors.horizontalCenter: parent.horizontalCenter; y: 10; options: [{ value: "world", label: "World Clock" }, { value: "alarms", label: "Alarms" }, { value: "stopwatch", label: "Stopwatch" }, { value: "timers", label: "Timers" }]; value: w.tab; onPicked: v => w.tab = v }
    IconBtn { visible: w.tab !== "stopwatch"; x: parent.width - 42; y: 10; icon: "add"; ink: w.hot; size: 22; tip: "Add"; onClicked: w.add() }

    // ── world ──
    Item {
        visible: w.tab === "world"; y: 56; width: parent.width; height: parent.height - y
        GridView {
            id: wg
            x: 16; width: parent.width - 24; height: parent.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 175))); cellHeight: 214
            model: st.zones
            delegate: Item {
                id: z
                required property string modelData
                required property int index
                readonly property var d: st.zone(modelData, w.now)
                readonly property bool night: d.h < 6 || d.h >= 18
                width: wg.cellWidth; height: wg.cellHeight
                HoverHandler { id: zh }
                Rectangle { anchors { fill: parent; margins: 5 } radius: 16; color: zh.hovered ? Theme.fill : "transparent" }
                Rectangle {
                    id: face
                    y: 16; width: 116; height: 116; radius: 58; anchors.horizontalCenter: parent.horizontalCenter
                    color: z.night ? "#1c1c1e" : "#ffffff"; border.width: 1; border.color: Theme.separator
                    readonly property color ink: z.night ? "white" : "#1c1c1e"
                    Repeater { model: 12; Text { required property int index; readonly property real a: (index + 1) * Math.PI / 6; x: 58 + Math.sin(a) * 46 - width / 2; y: 58 - Math.cos(a) * 46 - height / 2; text: index + 1; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Medium; color: face.ink } }
                    component Hand: Rectangle { property real a; property real len; x: 58 - width / 2; y: 58 - len; height: len; radius: width / 2; antialiasing: true; transform: Rotation { origin.x: width / 2; origin.y: len; angle: a } }
                    Hand { width: 4; len: 28; color: face.ink; a: (z.d.h % 12 + z.d.m / 60) * 30 }
                    Hand { width: 3; len: 42; color: face.ink; a: (z.d.m + z.d.s / 60) * 6 }
                    Hand { width: 1.4; len: 46; color: w.hot; a: z.d.s * 6 }
                    Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 4; color: w.hot }
                }
                Txt { y: 140; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: z.d.city; font.weight: Font.DemiBold }
                Txt { y: 158; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: w.hm(z.d.h, z.d.m) + " " + w.ap(z.d.h); font.features: ({ "tnum": 1 }) }
                Txt { y: 176; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: `${z.d.day}, ${z.d.offset}`; font.pixelSize: 11; color: Theme.text2 }
                IconBtn { visible: zh.hovered; x: parent.width - 36; y: 10; width: 24; height: 24; size: 16; icon: "close"; tip: "Remove"; onClicked: st.setZones(st.zones.filter((_, i) => i !== z.index)) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: { const l = st.zones.slice(); w.menu.popup([{ text: "Move Left", enabled: z.index > 0, action: () => { l.splice(z.index - 1, 0, l.splice(z.index, 1)[0]); st.setZones(l); } }, { text: "Move Right", enabled: z.index < l.length - 1, action: () => { l.splice(z.index + 1, 0, l.splice(z.index, 1)[0]); st.setZones(l); } }, { sep: true }, { text: "Remove", danger: true, action: () => st.setZones(l.filter((_, i) => i !== z.index)) }]); } }
            }
        }
        ScrollBar { flick: wg }
        Txt { anchors.centerIn: parent; visible: st.zones.length === 0; text: "Press + to add a city"; color: Theme.text3 }
    }
    Sheet {
        id: zs
        w: 380; title: "Add a City"
        function show() { zq.text = ""; open = true; zq.input.forceActiveFocus(); }
        readonly property var found: open ? st.findZones(zq.text) : []
        function use(z) { if (!st.zones.includes(z.id)) st.setZones(st.zones.concat([z.id])); open = false; }
        Field { id: zq; width: parent.width; icon: "search"; placeholder: "City or country"; clearable: true; onAccepted: if (zs.found.length) zs.use(zs.found[0]); onEscaped: zs.close() }
        ListView { id: zl; width: parent.width; height: 280; clip: true; model: zs.found; boundsBehavior: Flickable.StopAtBounds; delegate: SideRow { required property var modelData; width: zl.width; text: modelData.city; note: modelData.land; onClicked: zs.use(modelData) } }
    }

    // ── alarms ──
    Item {
        visible: w.tab === "alarms"; y: 56; width: parent.width; height: parent.height - y
        ListView {
            id: al
            anchors { fill: parent; leftMargin: 20; rightMargin: 20; bottomMargin: 30 }
            clip: true; spacing: 8; model: st.alarms; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: a
                required property var modelData
                width: al.width; height: 78; radius: 14; color: ah.hovered ? Theme.fillHover : Theme.fill
                HoverHandler { id: ah }
                opacity: 1
                readonly property color ink: modelData.on ? Theme.text : Theme.text3
                TapHandler { onTapped: es.edit(a.modelData) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: w.menu.popup([{ text: "Edit…", action: () => es.edit(a.modelData) }, { text: "Delete", danger: true, action: () => st.delAlarm(a.modelData.id) }]) }
                Txt { id: tt; x: 18; y: 8; height: 42; text: w.hm(a.modelData.h, a.modelData.m); font.family: Theme.display; font.pixelSize: 38; font.weight: Font.Light; color: a.ink }
                Txt { x: tt.x + tt.implicitWidth + 6; y: 24; text: w.ap(a.modelData.h); font.pixelSize: 17; color: a.ink }
                Txt { x: 18; y: 52; width: parent.width - 100; text: (a.modelData.label || "Alarm") + "  ·  " + w.days(a.modelData.days) + (a.modelData.snoozed ? "  ·  Rings again at " + Qt.formatTime(new Date(a.modelData.snoozed), w.h24 ? "HH:mm" : "h:mm AP") : a.modelData.on ? "  ·  " + (w.now, st.nextAlarm(a.modelData)) : ""); font.pixelSize: 12; color: Theme.text2 }
                Toggle { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } checked: a.modelData.on; onToggled: v => st.putAlarm(Object.assign({}, a.modelData, { on: v })) }
            }
        }
        ScrollBar { flick: al }
        Txt { anchors.centerIn: parent; visible: st.alarms.length === 0; text: "No alarms. Press + to add one."; color: Theme.text3 }
        Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } visible: st.alarms.length > 0; font.pixelSize: 11; color: Theme.text3; text: "Alarms ring with this window closed, but not while the PC is off or asleep." }
    }
    readonly property var dn: ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    function days(d) { d = (d ?? []).slice().sort(); const s = d.join(""); return s === "" ? "Once" : s === "1234567" ? "Every day" : s === "12345" ? "Weekdays" : s === "67" ? "Weekends" : d.map(i => dn[i]).join(", "); }
    Sheet {
        id: es
        dismissable: false
        Shortcut { sequence: "Escape"; enabled: es.open && !w.menu.open; onActivated: es.close() }
        w: 380
        property var a: ({ days: [] })
        title: a.id ? "Edit Alarm" : "New Alarm"
        function edit(x) { a = Object.assign({ snooze: true, sound: "alarm-clock-elapsed" }, x); lb.text = x.label ?? ""; open = true; }
        function set(k, v) { const n = Object.assign({}, a); n[k] = v; a = n; }
        onOpenChanged: if (!open) st.stopSound()
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; height: 96
            component Spin: Item {
                id: sp
                property int v; property int n; property int from: 0; property bool pad: true; signal picked(int to)
                width: 84; height: 96
                function bump(d) { picked(((v - from + d) % n + n) % n + from); }
                IconBtn { anchors.horizontalCenter: parent.horizontalCenter; width: 60; height: 20; icon: "keyboard_arrow_up"; onClicked: sp.bump(1) }
                Rectangle { y: 22; width: 84; height: 52; radius: 12; color: ti.activeFocus ? Qt.rgba(1, 0.62, 0.04, 0.25) : Theme.fill
                    TextInput { id: ti; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: sp.pad ? w.two(sp.v) : sp.v; font.family: Theme.display; font.pixelSize: 36; color: Theme.text; selectByMouse: true; selectionColor: w.hot; validator: IntValidator { bottom: 0; top: 59 } maximumLength: 2; activeFocusOnTab: true
                        onActiveFocusChanged: if (activeFocus) selectAll(); else done()
                        onEditingFinished: done()
                        function done() { const n = parseInt(text); if (!isNaN(n) && n >= sp.from && n < sp.from + sp.n) sp.picked(n); text = Qt.binding(() => sp.pad ? w.two(sp.v) : sp.v); }
                        Keys.onUpPressed: sp.bump(1); Keys.onDownPressed: sp.bump(-1) } }
                IconBtn { y: 76; anchors.horizontalCenter: parent.horizontalCenter; width: 60; height: 20; icon: "keyboard_arrow_down"; onClicked: sp.bump(-1) }
                WheelHandler { onWheel: e => sp.bump(e.angleDelta.y > 0 ? 1 : -1) }
            }
            Spin { n: w.h24 ? 24 : 12; from: w.h24 ? 0 : 1; pad: w.h24; v: w.h24 ? es.a.h ?? 0 : ((es.a.h ?? 0) % 12 || 12); onPicked: x => es.set("h", w.h24 ? x : x % 12 + ((es.a.h ?? 0) >= 12 ? 12 : 0)) }
            Txt { text: ":"; height: 94; font.pixelSize: 36; font.family: Theme.display }
            Spin { n: 60; v: es.a.m ?? 0; onPicked: x => es.set("m", x) }
            Segmented { visible: !w.h24; y: 34; options: [{ value: 0, label: "AM" }, { value: 1, label: "PM" }]; value: (es.a.h ?? 0) >= 12 ? 1 : 0; onPicked: v => es.set("h", (es.a.h ?? 0) % 12 + v * 12) }
        }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            Repeater { model: 7; Rectangle { id: dd; required property int index; readonly property bool on: (es.a.days ?? []).includes(index + 1); width: 40; height: 30; radius: 15; color: on ? w.hot : Theme.fill; Txt { anchors.centerIn: parent; text: w.dn[dd.index + 1]; font.pixelSize: 12; font.weight: Font.Medium; color: dd.on ? "white" : Theme.text } TapHandler { onTapped: es.set("days", dd.on ? es.a.days.filter(d => d !== dd.index + 1) : (es.a.days ?? []).concat([dd.index + 1])) } } } }
        Field { id: lb; width: parent.width; placeholder: "Label"; onAccepted: es.done(); onEscaped: es.close() }
        Item { width: parent.width; height: 28; Txt { height: 28; text: "Sound" } Hover { id: sb; anchors.right: parent.right; width: sl2.implicitWidth + 36; height: 28; color: Theme.fill; Txt { id: sl2; x: 10; height: 28; text: w.sname(es.a.sound) } Sym { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "unfold_more"; size: 16 } onClicked: w.menu.popupAt(sb, st.sounds().map(s => ({ text: w.sname(s), checked: es.a.sound === s, action: () => { es.set("sound", s); st.playSound(s); } }))) } }
        Item { width: parent.width; height: 28; Txt { height: 28; text: "Allow snooze (9 minutes)" } Toggle { anchors.right: parent.right; y: 5; checked: !!es.a.snooze; onToggled: v => es.set("snooze", v) } }
        function done() { st.putAlarm(Object.assign({}, a, { label: lb.text.trim(), on: true })); open = false; }
        Item { width: parent.width; height: 34; Btn { visible: !!es.a.id; y: 6; text: "Delete"; danger: true; onClicked: { st.delAlarm(es.a.id); es.open = false; } } Row { y: 6; anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: es.close() } Btn { text: "Save"; primary: true; onClicked: { forceActiveFocus(); es.done(); } } } }
    }
    function sname(s) { return ({ "alarm-clock-elapsed": "Alarm Clock", "phone-incoming-call": "Ringtone", "bell": "Bell", "complete": "Chime", "message-new-instant": "Pop", "window-attention": "Attention", "service-login": "Welcome" })[s] ?? s ?? "Alarm Clock"; }

    // ── stopwatch: survives closing the window ──
    Item {
        id: sw
        visible: w.tab === "stopwatch"; y: 56; width: parent.width; height: parent.height - y
        property real base: Os.setting("swBase", 0)
        property real from: Os.setting("swFrom", 0)
        property var laps: Os.setting("swLaps", [])
        readonly property bool running: from > 0
        property real ms: base
        function keep() { Os.setSetting("swBase", base); Os.setSetting("swFrom", from); Os.setSetting("swLaps", laps); }
        function upd() { ms = base + (from > 0 ? Date.now() - from : 0); }
        function toggle() { if (running) { base += Date.now() - from; from = 0; } else from = Date.now(); upd(); keep(); }
        function lap() { const t = base + Date.now() - from; laps = [t].concat(laps); keep(); }
        function reset() { base = 0; from = 0; laps = []; upd(); keep(); }
        FrameAnimation { running: sw.running && sw.visible && w.visible; onTriggered: sw.upd() }
        Component.onCompleted: upd()
        Txt { width: parent.width; y: 20; height: 100; horizontalAlignment: Text.AlignHCenter; text: w.dur(sw.ms, true); font.family: Theme.display; font.pixelSize: 84; font.weight: Font.Thin; font.features: ({ "tnum": 1 }) }
        component Round: Rectangle { id: rb; property string t; property color c; signal hit; width: 84; height: 84; radius: 42; color: Qt.rgba(c.r, c.g, c.b, m.pressed ? 0.42 : m.containsMouse ? 0.32 : 0.24); opacity: enabled ? 1 : 0.4; Rectangle { anchors { fill: parent; margins: 3 } radius: 40; color: "transparent"; border.width: 1.5; border.color: Theme.dark ? Qt.rgba(0, 0, 0, 0.5) : Qt.rgba(1, 1, 1, 0.8) } Txt { anchors.centerIn: parent; text: rb.t; font.pixelSize: 15; font.weight: Font.Medium; color: rb.c } MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: rb.hit() } }
        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 136; spacing: 130
            Round { t: sw.running ? "Lap" : "Reset"; c: Theme.dark ? "#d0d0d4" : "#48484c"; enabled: sw.running || sw.ms > 0; onHit: sw.running ? sw.lap() : sw.reset() }
            Round { t: sw.running ? "Stop" : "Start"; c: sw.running ? Theme.red : Theme.dark ? "#30d158" : "#1f9d3a"; onHit: sw.toggle() } }
        ListView {
            id: ll
            y: 238; width: Math.min(460, parent.width - 40); anchors.horizontalCenter: parent.horizontalCenter; height: parent.height - y - 10; clip: true; boundsBehavior: Flickable.StopAtBounds
            readonly property var splits: sw.laps.map((t, i) => t - (sw.laps[i + 1] ?? 0))
            readonly property real best: Math.min(...splits)
            readonly property real worst: Math.max(...splits)
            model: (sw.ms > 0 ? 1 : 0) + sw.laps.length
            delegate: Item {
                required property int index
                readonly property int k: sw.ms > 0 ? index - 1 : index
                readonly property real v: k < 0 ? sw.ms - (sw.laps[0] ?? 0) : ll.splits[k] ?? 0
                readonly property color ink: k >= 0 && sw.laps.length > 1 ? (v === ll.best ? Theme.green : v === ll.worst ? Theme.red : Theme.text) : Theme.text
                width: ll.width; height: 32
                Rectangle { width: parent.width; height: 1; color: Theme.separator }
                Txt { x: 6; height: 32; text: "Lap " + (sw.laps.length - k); color: parent.ink }
                Txt { width: parent.width - 6; height: 32; horizontalAlignment: Text.AlignRight; text: w.dur(parent.v, true); font.features: ({ "tnum": 1 }); color: parent.ink }
            }
        }
    }

    // ── timers ──
    function start(t) { st.putTimer({ id: t.id ?? "", label: t.label ?? "", length: t.length, sound: t.sound ?? "alarm-clock-elapsed", end: Date.now() + (t.left > 0 ? t.left : t.length), left: 0 }); }
    Item {
        visible: w.tab === "timers"; y: 56; width: parent.width; height: parent.height - y
        property real clock: 0
        id: tm
        FrameAnimation { running: tm.visible && w.visible && st.timers.some(t => t.end > 0); onTriggered: tm.clock = Date.now() }
        GridView {
            id: tg
            x: 16; width: parent.width - 24; height: parent.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 220))); cellHeight: 236; model: st.timers
            delegate: Item {
                id: t
                required property var modelData
                readonly property bool on: modelData.end > 0
                readonly property real rem: on ? Math.max(0, modelData.end - (tm.clock || Date.now())) : modelData.left || modelData.length
                readonly property bool paused: !on && modelData.left > 0 && modelData.left < modelData.length
                width: tg.cellWidth; height: tg.cellHeight
                Item {
                    y: 8; width: 168; height: 168; anchors.horizontalCenter: parent.horizontalCenter
                    Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                        ShapePath { fillColor: "transparent"; strokeColor: Theme.fillPress; strokeWidth: 7; PathAngleArc { centerX: 84; centerY: 84; radiusX: 78; radiusY: 78; startAngle: 0; sweepAngle: 360 } }
                        ShapePath { fillColor: "transparent"; strokeColor: t.paused ? Theme.text3 : w.hot; strokeWidth: 7; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 84; centerY: 84; radiusX: 78; radiusY: 78; startAngle: -90; sweepAngle: 360 * Math.min(1, t.rem / Math.max(1, t.modelData.length)) } } }
                    Txt { anchors.centerIn: parent; text: w.dur(t.rem); font.family: Theme.display; font.pixelSize: t.rem >= 3600000 ? 30 : 38; font.weight: Font.Light; font.features: ({ "tnum": 1 }) }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 46; width: 110; horizontalAlignment: Text.AlignHCenter; text: t.modelData.label; font.pixelSize: 11; color: Theme.text2 }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 108; visible: t.on; text: "Ends " + Qt.formatTime(new Date(t.modelData.end), w.h24 ? "HH:mm" : "h:mm AP"); font.pixelSize: 11; color: Theme.text2 }
                }
                Row { anchors.horizontalCenter: parent.horizontalCenter; y: 186; spacing: 8
                    IconBtn { width: 34; height: 34; radius: 17; color: hovered ? Theme.fillPress : Theme.fill; icon: "close"; tip: "Remove"; onClicked: st.delTimer(t.modelData.id) }
                    IconBtn { width: 34; height: 34; radius: 17; color: hovered ? Theme.fillPress : Theme.fill; icon: "replay"; tip: "Start over"; onClicked: st.putTimer(Object.assign({}, t.modelData, { end: 0, left: t.modelData.length })) }
                    IconBtn { width: 34; height: 34; radius: 17; color: Qt.rgba(1, 0.62, 0.04, hovered ? 0.45 : 0.3); fill: 1; icon: t.on ? "pause" : "play_arrow"; tip: t.on ? "Pause" : "Start"; onClicked: t.on ? st.putTimer(Object.assign({}, t.modelData, { end: 0, left: t.modelData.end - Date.now() })) : w.start(t.modelData) }
                }
            }
        }
        Column { anchors.centerIn: parent; visible: st.timers.length === 0; spacing: 12; Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "No timers"; color: Theme.text3 } Row { spacing: 8; Repeater { model: [1, 3, 5, 10, 15, 30]; Btn { required property int modelData; text: modelData + " min"; onClicked: w.start({ length: modelData * 60000 }) } } } }
    }
    Sheet {
        id: ts
        w: 360; title: "New Timer"
        onOpenChanged: if (open) { tl.text = ""; hh.text = ""; mm.text = "5"; ss.text = ""; mm.input.forceActiveFocus(); mm.input.selectAll(); }
        function go() { const n = ((parseInt(hh.text) || 0) * 3600 + (parseInt(mm.text) || 0) * 60 + (parseInt(ss.text) || 0)) * 1000; if (n <= 0 || n > 360000000) return; w.start({ label: tl.text.trim(), length: n }); open = false; }
        Row { spacing: 8; Field { id: hh; width: 60; placeholder: "0"; onAccepted: ts.go(); onEscaped: ts.close() } Txt { text: "h"; height: 28 } Field { id: mm; width: 60; placeholder: "0"; onAccepted: ts.go(); onEscaped: ts.close() } Txt { text: "min"; height: 28 } Field { id: ss; width: 60; placeholder: "0"; onAccepted: ts.go(); onEscaped: ts.close() } Txt { text: "s"; height: 28 } }
        Field { id: tl; width: parent.width; placeholder: "Label"; onAccepted: ts.go(); onEscaped: ts.close() }
        Row { spacing: 6; Repeater { model: [1, 3, 5, 10, 15, 30]; Hover { required property int modelData; width: 48; height: 28; color: Theme.fill; Txt { anchors.centerIn: parent; text: modelData + " m"; font.pixelSize: 12 } onClicked: { hh.text = ""; ss.text = ""; mm.text = modelData; } } } }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: ts.close() } Btn { text: "Start"; primary: true; onClicked: ts.go() } }
    }
}
