import QtQuick
import Kit
Frame {
    id: w
    width: 1080; height: 700; minimumWidth: 560; minimumHeight: 480
    title: "Calendar"
    side: width < 720 ? 0 : 210      // half a Split View: the month gets the room
    readonly property color hot: Theme.red
    readonly property int ws: Os.prefs.weekStart ?? 1      // first day of the week, as in System Settings
    readonly property bool h24: Os.prefs.clock24h ?? false
    property string view: Os.setting("view", "month")
    onViewChanged: Os.setSetting("view", view)
    property date day: strip(new Date())
    property date today: strip(new Date())
    Timer { interval: 30000; running: true; repeat: true; onTriggered: { const t = w.strip(new Date()); if (+t !== +w.today) w.today = t; mins = new Date().getHours() * 60 + new Date().getMinutes(); } }
    property int mins: new Date().getHours() * 60 + new Date().getMinutes()
    CalStore { id: st; onChanged: w.rev++ }
    property int rev: 0
    function strip(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
    function add(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); }
    function monday(d) { return add(d, -((d.getDay() - ws + 7) % 7)); }
    function key(d) { return d.getFullYear() * 10000 + d.getMonth() * 100 + d.getDate(); }
    function same(a, b) { return key(a) === key(b); }
    function time(d) { return Qt.formatTime(d, h24 ? "HH:mm" : d.getMinutes() ? "h:mm AP" : "h AP"); }
    function step(n) { day = view === "month" ? (() => { const f = new Date(day.getFullYear(), day.getMonth() + n, 1), last = new Date(f.getFullYear(), f.getMonth() + 1, 0).getDate(); return new Date(f.getFullYear(), f.getMonth(), Math.min(day.getDate(), last)); })() : add(day, view === "week" ? 7 * n : n); }
    function create(d, allDay) { const n = new Date(), s = new Date(d); if (!s.getHours() && !allDay) s.setHours(same(d, today) ? Math.min(23, n.getHours() + 1) : 9, 0, 0, 0); es.edit({ title: "", start: s, end: allDay ? add(s, 1) : new Date(+s + 3600000), allDay: !!allDay, cal: Os.setting("cal", st.calendars[0]?.name ?? "Home"), alarms: allDay ? [] : [15], freq: "", interval: 1, byDay: [] }); }
    // events of the visible range, by day
    readonly property var range: view === "month" ? [monday(new Date(day.getFullYear(), day.getMonth(), 1)), add(monday(new Date(day.getFullYear(), day.getMonth(), 1)), 41)] : view === "week" ? [monday(day), add(monday(day), 6)] : [day, day]
    readonly property var events: { rev; return st.between(range[0], range[1]); }
    readonly property var byDay: { const m = {}; for (const e of events) { let d = strip(e.start); const end = e.allDay ? add(strip(e.end), -1) : +e.end > +e.start ? strip(new Date(+e.end - 1)) : d; for (let i = 0; i < 400 && +d <= +end; i++, d = add(d, 1)) { const k = key(d); (m[k] = m[k] ?? []).push(e); } } return m; }
    function on(d) { return byDay[key(d)] ?? []; }
    function eventMenu(e) { menu.popup([{ text: "Edit…", icon: "edit", action: () => es.edit(e) }, { text: "Duplicate", icon: "content_copy", action: () => { const c = Object.assign({}, e, { uid: "" }); st.put(c); } }, { text: "Calendar", icon: "event_note", sub: st.calendars.map(c => ({ text: c.name, color: c.color, action: () => st.put(Object.assign({}, e, { cal: c.name, start: e.first, end: new Date(+e.first + (+e.end - +e.start)) })) })) }, { sep: true }, { text: "Delete", icon: "delete", danger: true, action: () => del(e) }]); }
    function del(e) { if (!e.repeats) return st.remove(e.uid); ask.show({ title: `Delete “${e.title}”?`, text: "This event repeats.", buttons: [{ text: "Cancel", cancel: true }, { text: "Only This One", action: () => st.remove(e.uid, e.start) }, { text: "All of Them", danger: true, primary: true, action: () => st.remove(e.uid) }] }); }
    function importFile(p) { const c = Os.setting("cal", st.calendars[0]?.name ?? "Home"), n = st.import(p, c); ask.show({ title: n < 0 ? "The file couldn’t be read" : n === 0 ? "No events found" : `${n} event${n > 1 ? "s" : ""} added to “${c}”`, buttons: [{ text: "OK", primary: true, cancel: true }] }); }
    Component.onCompleted: { Sys.args.forEach(a => { if (a.endsWith(".ics")) importFile(a); }); clk.ensureRinger(); keys.forceActiveFocus(); }
    ClockStore { id: clk }                  // reminders come from the same ringer as alarms
    Connections { target: Os; function onCommand(a) { a.forEach(x => { if (x.endsWith(".ics")) w.importFile(x); }); } }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.create(w.day) }
    Shortcut { sequence: "Ctrl+F"; onActivated: q.input.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+T"; onActivated: w.day = w.today }
    Shortcut { sequence: "Ctrl+1"; onActivated: w.view = "day" }
    Shortcut { sequence: "Ctrl+2"; onActivated: w.view = "week" }
    Shortcut { sequence: "Ctrl+3"; onActivated: w.view = "month" }
    Item { id: keys; focus: true; Keys.onPressed: e => { const k = ({ [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -7, [Qt.Key_Down]: 7 })[e.key]; if (k) { w.day = w.add(w.day, k); e.accepted = true; } else if (e.key === Qt.Key_PageUp) w.step(-1); else if (e.key === Qt.Key_PageDown) w.step(1); else if (e.key === Qt.Key_Return) w.create(w.day); else if (e.key === Qt.Key_Home) w.day = w.today; } }

    // ── sidebar ──
    Column {
        visible: w.side > 0
        x: 12; y: w.barH + 4; width: w.side - 24; spacing: 14
        Field { id: q; width: parent.width; icon: "search"; placeholder: "Search events"; clearable: true; onEscaped: keys.forceActiveFocus() }
        Item {
            id: mini
            width: parent.width; height: 178
            property date m: new Date(w.day.getFullYear(), w.day.getMonth(), 1)
            readonly property date first: w.monday(m)
            Txt { x: 4; height: 22; text: Qt.formatDate(mini.m, "MMMM yyyy"); font.weight: Font.DemiBold }
            Row { anchors.right: parent.right; IconBtn { width: 22; height: 22; size: 16; icon: "chevron_left"; onClicked: mini.m = new Date(mini.m.getFullYear(), mini.m.getMonth() - 1, 1) } IconBtn { width: 22; height: 22; size: 16; icon: "chevron_right"; onClicked: mini.m = new Date(mini.m.getFullYear(), mini.m.getMonth() + 1, 1) } }
            Connections { target: w; function onDayChanged() { mini.m = new Date(w.day.getFullYear(), w.day.getMonth(), 1); } }
            Grid { y: 26; columns: 7
                Repeater { model: [0, 1, 2, 3, 4, 5, 6].map(i => "SMTWTFS"[(i + w.ws) % 7]); Txt { required property string modelData; width: mini.width / 7; height: 18; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 10; font.weight: Font.DemiBold; color: Theme.text3 } }
                Repeater { model: 42; Item { id: md; required property int index; readonly property date d: w.add(mini.first, index); readonly property bool now: w.same(d, w.today); readonly property bool sel: w.same(d, w.day); width: mini.width / 7; height: 22
                    Rectangle { anchors.centerIn: parent; width: 21; height: 21; radius: 11; color: md.now ? w.hot : md.sel ? Theme.fillPress : "transparent" }
                    Txt { anchors.centerIn: parent; text: md.d.getDate(); font.pixelSize: 11; font.weight: md.now ? Font.Bold : Font.Normal; color: md.now ? "white" : md.d.getMonth() === mini.m.getMonth() ? Theme.text : Theme.text3 }
                    TapHandler { onTapped: { w.day = md.d; keys.forceActiveFocus(); } } } } }
        }
        Column { width: parent.width; spacing: 1
            Item { width: parent.width; height: 24; Txt { x: 4; height: 24; text: "Calendars"; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.text2 } IconBtn { anchors.right: parent.right; width: 24; height: 24; size: 16; icon: "add"; tip: "New calendar"; onClicked: cs.edit(null) } }
            Repeater { model: st.calendars
                Hover { id: cr; required property var modelData; width: parent.width; height: 28
                    Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; radius: 5; color: cr.modelData.on ? cr.modelData.color : "transparent"; border.width: 1.5; border.color: cr.modelData.color; Sym { anchors.centerIn: parent; visible: cr.modelData.on; text: "check"; size: 12; weight: 700; color: "white" } }
                    Txt { x: 30; width: parent.width - 36; height: 28; text: cr.modelData.name }
                    onClicked: st.setVisible(modelData.name, !modelData.on)
                    onRightClicked: w.menu.popup([{ text: "Edit…", icon: "edit", action: () => cs.edit(modelData) }, { text: "Export…", icon: "ios_share", action: () => w.picker.show({ mode: "save", name: modelData.name + ".ics", done: l => st.exportTo(modelData.name, l[0]) }) }, { sep: true }, { text: "Move to Trash", icon: "delete", danger: true, enabled: st.calendars.length > 1, action: () => w.ask.show({ title: `Move “${modelData.name}” to the Trash?`, text: "Its events go with it.", buttons: [{ text: "Cancel", cancel: true }, { text: "Move to Trash", danger: true, primary: true, action: () => st.removeCalendar(modelData.name) }] }) }]) } }
        }
    }
    SideRow { visible: w.side > 0; x: 8; width: w.side - 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; icon: "upload_file"; tint: Theme.text2; text: "Import…"; onClicked: w.picker.show({ mode: "open", globs: ["*.ics"], done: l => w.importFile(l[0]) }) }

    // ── main ──
    Item {
        id: main
        x: w.side + 1; width: parent.width - x; height: parent.height
        readonly property bool tight: width < 640
        Txt { x: w.side > 0 ? 18 : 92; y: 6; height: 36; width: tools.x - x - 10; textFormat: Text.StyledText; text: w.view === "day" ? `<b>${Qt.formatDate(w.day, main.tight ? "d MMM" : "d MMMM")}</b> ${Qt.formatDate(w.day, main.tight ? "yyyy" : "yyyy, dddd")}` : `<b>${Qt.formatDate(w.day, main.tight ? "MMM" : "MMMM")}</b> ${Qt.formatDate(w.day, "yyyy")}${w.view === "week" && !main.tight ? "  ·  Week " + st.week(w.day) : ""}`; font.pixelSize: 22; font.family: Theme.display }
        Row { id: tools; anchors.right: parent.right; anchors.rightMargin: 14; y: 10; spacing: 6
            Segmented { options: [{ value: "day", label: "Day" }, { value: "week", label: "Week" }, { value: "month", label: "Month" }]; value: w.view; onPicked: v => { w.view = v; keys.forceActiveFocus(); } }
            IconBtn { icon: "chevron_left"; onClicked: w.step(-1) } Btn { text: "Today"; implicitWidth: 64; onClicked: { w.day = w.today; keys.forceActiveFocus(); } } IconBtn { icon: "chevron_right"; onClicked: w.step(1) }
            IconBtn { icon: "add"; size: 22; ink: w.hot; tip: "New event"; onClicked: w.create(w.day) } }

        // search results
        ListView {
            id: sr
            visible: q.text.trim() !== ""; x: 18; y: 56; width: parent.width - 36; height: parent.height - y; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: visible ? (w.rev, st.search(q.text.trim())) : []
            delegate: Hover { id: s; required property var modelData; width: sr.width; height: 46; Rectangle { x: 8; y: 8; width: 4; height: 30; radius: 2; color: s.modelData.color } Txt { x: 22; y: 5; width: parent.width - 30; text: s.modelData.title || "New Event"; font.weight: Font.Medium } Txt { x: 22; y: 24; width: parent.width - 30; font.pixelSize: 11; color: Theme.text2; text: Qt.formatDate(s.modelData.start, "ddd d MMM yyyy") + (s.modelData.allDay ? "" : ", " + w.time(s.modelData.start)) + (s.modelData.repeats ? "  ·  Repeats" : "") + (s.modelData.place ? "  ·  " + s.modelData.place : "") } onClicked: { w.day = w.strip(modelData.start); q.text = ""; } onRightClicked: w.eventMenu(modelData) }
            Txt { anchors.centerIn: parent; visible: sr.count === 0; text: "No matching events"; color: Theme.text3 }
        }

        // month
        Item {
            visible: w.view === "month" && !sr.visible; y: 54; width: parent.width; height: parent.height - y
            readonly property date first: w.range[0]
            id: mv
            Row { Repeater { model: [0, 1, 2, 3, 4, 5, 6].map(i => ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][(i + w.ws) % 7]); Txt { required property string modelData; width: mv.width / 7; height: 22; horizontalAlignment: Text.AlignRight; rightPadding: 10; text: modelData; font.pixelSize: 11; color: Theme.text2 } } }
            Repeater {
                model: 42
                Item {
                    id: c
                    required property int index
                    readonly property date d: w.add(mv.first, index)
                    readonly property bool now: w.same(d, w.today)
                    readonly property bool cur: d.getMonth() === w.day.getMonth()
                    readonly property var ev: w.on(d)
                    readonly property int fit: Math.max(0, Math.floor((height - 30) / 19))
                    x: (index % 7) * mv.width / 7; y: 24 + Math.floor(index / 7) * (mv.height - 24) / 6; width: mv.width / 7; height: (mv.height - 24) / 6
                    Rectangle { anchors.fill: parent; color: w.same(c.d, w.day) ? Theme.fill : [0, 6].includes((index + w.ws) % 7) ? Theme.stripe : "transparent" }
                    Rectangle { width: parent.width; height: 1; color: Theme.separator } Rectangle { visible: c.index % 7 > 0; width: 1; height: parent.height; color: Theme.separator }
                    MouseArea { anchors.fill: parent; onClicked: { w.day = c.d; keys.forceActiveFocus(); } onDoubleClicked: w.create(c.d) }
                    Rectangle { visible: c.now; x: parent.width - 30; y: 4; width: 24; height: 22; radius: 11; color: w.hot }
                    Txt { x: parent.width - 38; y: 4; width: 40; height: 22; horizontalAlignment: Text.AlignHCenter; text: c.d.getDate() === 1 && !c.now ? "" : c.d.getDate(); font.weight: c.now ? Font.Bold : Font.Normal; color: c.now ? "white" : c.cur ? Theme.text : Theme.text3 }
                    Txt { visible: c.d.getDate() === 1 && !c.now; anchors.right: parent.right; anchors.rightMargin: 10; y: 4; height: 22; text: Qt.formatDate(c.d, "d MMM"); color: c.cur ? Theme.text : Theme.text3 }
                    Repeater {
                        model: c.ev.length > c.fit ? c.ev.slice(0, Math.max(0, c.fit - 1)) : c.ev
                        Rectangle {
                            id: ce
                            required property var modelData
                            required property int index
                            readonly property color col: modelData.color
                            x: 4; y: 28 + index * 19; width: c.width - 8; height: 17; radius: 5
                            color: modelData.allDay ? Qt.rgba(col.r, col.g, col.b, cm.containsMouse ? 0.95 : 0.80) : cm.containsMouse ? Theme.fillHover : "transparent"
                            opacity: c.cur ? 1 : 0.55
                            Rectangle { visible: !ce.modelData.allDay; x: 4; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: ce.col }
                            Txt { x: ce.modelData.allDay ? 6 : 15; width: parent.width - x - (tl.visible ? tl.implicitWidth + 6 : 4); height: 17; text: ce.modelData.title || "New Event"; font.pixelSize: 11; color: ce.modelData.allDay ? "white" : Theme.text }
                            Txt { id: tl; visible: !ce.modelData.allDay && ce.width > 100; anchors.right: parent.right; anchors.rightMargin: 3; height: 17; text: w.time(ce.modelData.start); font.pixelSize: 10; color: Theme.text2 }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { w.day = c.d; m.button === Qt.RightButton ? w.eventMenu(ce.modelData) : es.edit(ce.modelData); }
                                drag.target: null; property point p; onPressed: m => p = Qt.point(m.x, m.y)
                                onReleased: m => { const t = ce.mapToItem(mv, m.x, m.y); if (Math.hypot(m.x - p.x, m.y - p.y) < 12) return; const i = Math.floor((t.y - 24) / ((mv.height - 24) / 6)) * 7 + Math.floor(t.x / (mv.width / 7)); const by = i - c.index; if (i >= 0 && i < 42 && by) w.shift(ce.modelData, by * 1440); } }
                        }
                    }
                    Txt { visible: c.ev.length > c.fit; x: 8; y: 28 + Math.max(0, c.fit - 1) * 19; height: 17; text: `${c.ev.length - Math.max(0, c.fit - 1)} more…`; font.pixelSize: 11; color: Theme.text2; TapHandler { onTapped: { w.day = c.d; w.view = "day"; } } }
                }
            }
            WheelHandler { property real acc: 0; onWheel: e => { acc += e.angleDelta.y; if (Math.abs(acc) >= 120) { w.step(acc > 0 ? -1 : 1); acc = 0; } } }
        }

        // day and week
        Item {
            id: tv
            visible: w.view !== "month" && !sr.visible; y: 54; width: parent.width; height: parent.height - y
            readonly property int n: w.view === "week" ? 7 : 1
            readonly property date first: w.range[0]
            readonly property real cw: (width - 56) / n
            readonly property int alls: { let m = 0; for (let i = 0; i < n; i++) m = Math.max(m, w.on(w.add(first, i)).filter(e => e.allDay).length); return Math.min(4, m); }
            readonly property real head: (n > 1 ? 30 : 0) + alls * 19 + 6
            Repeater { model: tv.visible ? tv.n : 0; Item { id: hd; required property int index; readonly property date d: w.add(tv.first, index); readonly property bool now: w.same(d, w.today); x: 56 + index * tv.cw; width: tv.cw; height: tv.head
                Row { visible: tv.n > 1; anchors.horizontalCenter: parent.horizontalCenter; spacing: 5; Txt { height: 26; text: Qt.formatDate(hd.d, "ddd"); color: Theme.text2 } Rectangle { width: 26; height: 26; radius: 13; color: hd.now ? w.hot : "transparent"; Txt { anchors.centerIn: parent; text: hd.d.getDate(); font.weight: Font.DemiBold; color: hd.now ? "white" : Theme.text } } }
                Repeater { model: w.on(hd.d).filter(e => e.allDay).slice(0, 4); Rectangle { required property var modelData; required property int index; x: 2; y: (tv.n > 1 ? 30 : 0) + index * 19; width: hd.width - 5; height: 17; radius: 5; color: modelData.color; opacity: 0.85; Txt { x: 6; width: parent.width - 8; height: 17; text: parent.modelData.title; font.pixelSize: 11; color: "white" } TapHandler { onTapped: es.edit(parent.modelData) } TapHandler { acceptedButtons: Qt.RightButton; onTapped: w.eventMenu(parent.modelData) } } } } }
            Rectangle { y: tv.head; width: parent.width; height: 1; color: Theme.separator }
            Flickable {
                id: tf
                y: tv.head + 1; width: parent.width; height: parent.height - y; clip: true; contentHeight: 24 * 48 + 16; boundsBehavior: Flickable.StopAtBounds
                Component.onCompleted: contentY = Math.max(0, Math.min(contentHeight - height, (Math.min(w.mins, 1100) / 60 - 2) * 48))
                Repeater { model: 24; Item { required property int index; y: 8 + index * 48; width: tf.width; Rectangle { x: 56; width: parent.width - 56; height: 1; color: Theme.separator } Txt { visible: index > 0; width: 48; y: -8; height: 16; horizontalAlignment: Text.AlignRight; font.pixelSize: 10; color: Theme.text3; text: w.h24 ? String(index).padStart(2, "0") + ":00" : `${index % 12 || 12} ${index < 12 ? "AM" : "PM"}` } } }
                Repeater {
                    model: tv.visible ? tv.n : 0
                    Item {
                        id: col
                        required property int index
                        readonly property date d: w.add(tv.first, index)
                        x: 56 + index * tv.cw; y: 8; width: tv.cw; height: 24 * 48
                        Rectangle { visible: col.index > 0; width: 1; height: parent.height; color: Theme.separator }
                        // overlapping events share the width
                        readonly property var laid: {
                            const l = w.on(d).filter(e => !e.allDay).map(e => ({ e: e, a: Math.max(0, (+e.start - +d) / 60000), b: Math.min(1440, Math.max((+e.end - +d) / 60000, (+e.start - +d) / 60000 + 20)) })).sort((x, y) => x.a - y.a || y.b - x.b);
                            let grp = [], end = -1; const out = [], close = () => { const n = Math.max(0, ...grp.map(g => g.c)) + 1; grp.forEach(g => g.n = n); grp = []; };
                            for (const x of l) { if (x.a >= end) { close(); end = -1; } const used = grp.filter(g => g.b > x.a).map(g => g.c); let c = 0; while (used.includes(c)) c++; x.c = c; grp.push(x); end = Math.max(end, x.b); out.push(x); } close(); return out;
                        }
                        MouseArea {
                            anchors.fill: parent; property real y0: -1; property real y1: -1
                            function snap(v) { return Math.max(0, Math.min(1440, Math.round(v / 48 * 4) * 15)); }
                            preventStealing: true
                            onPressed: m => { y0 = snap(m.y - 6); y1 = y0; w.day = col.d; keys.forceActiveFocus(); }
                            onPositionChanged: m => y1 = snap(m.y)
                            onReleased: { if (Math.abs(y1 - y0) >= 15) { const a = Math.min(y0, y1), b = Math.max(y0, y1); es.edit({ title: "", start: new Date(+col.d + a * 60000), end: new Date(+col.d + b * 60000), allDay: false, cal: Os.setting("cal", st.calendars[0]?.name ?? "Home"), alarms: [15], freq: "", interval: 1, byDay: [] }); } y0 = y1 = -1; }
                            onDoubleClicked: m => { const s = new Date(+col.d + Math.floor(m.y / 48) * 3600000); w.create(s); }
                            Rectangle { visible: parent.y0 >= 0 && Math.abs(parent.y1 - parent.y0) >= 15; x: 2; width: parent.width - 6; y: Math.min(parent.y0, parent.y1) * 0.8; height: Math.abs(parent.y1 - parent.y0) * 0.8; radius: 6; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) }
                        }
                        Repeater {
                            model: col.laid
                            Rectangle {
                                id: b
                                required property var modelData
                                readonly property color c: modelData.e.color
                                property real dy: 0
                                property real grow: 0
                                x: 2 + modelData.c * (col.width - 6) / modelData.n; width: (col.width - 6) / modelData.n - 2; y: modelData.a * 0.8 + dy; height: Math.max(15, (modelData.b - modelData.a) * 0.8 - 1 + grow); radius: 6; clip: true; z: dm.pressed || gm.pressed ? 5 : 1
                                color: Theme.dark ? Qt.rgba(c.r * 0.42, c.g * 0.42, c.b * 0.42, 0.94) : Qt.rgba(0.75 + c.r * 0.25, 0.75 + c.g * 0.25, 0.75 + c.b * 0.25, 0.94)
                                Rectangle { width: 3; height: parent.height; color: b.c }
                                Txt { x: 8; y: height < 15 ? 0 : 2; width: parent.width - 10; height: 15; text: b.modelData.e.title || "New Event"; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.dark ? Qt.lighter(b.c, 1.5) : Qt.darker(b.c, 2.0) }
                                Txt { visible: b.height > 32; x: 8; y: 17; width: parent.width - 10; height: 14; font.pixelSize: 10; text: w.time(new Date(+b.modelData.e.start + w.snap15(b.dy) * 60000)) + (b.modelData.e.place ? " · " + b.modelData.e.place : ""); color: Theme.dark ? Qt.lighter(b.c, 1.5) : Qt.darker(b.c, 2.0) }
                                MouseArea { id: dm; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; preventStealing: true; property real sy; property bool mv: false
                                    onPressed: m => { sy = mapToItem(col, 0, m.y).y; mv = false; }
                                    onPositionChanged: m => { const d = mapToItem(col, 0, m.y).y - sy; if (Math.abs(d) > 5) mv = true; if (mv && m.buttons & Qt.LeftButton) b.dy = d; }
                                    onReleased: { if (mv) { const n = w.snap15(b.dy); b.dy = 0; if (n) w.shift(b.modelData.e, n); } }
                                    onClicked: m => { if (mv) return; m.button === Qt.RightButton ? w.eventMenu(b.modelData.e) : es.edit(b.modelData.e); } }
                                MouseArea { id: gm; anchors.bottom: parent.bottom; width: parent.width; height: 6; cursorShape: Qt.SizeVerCursor; preventStealing: true; property real sy; onPressed: m => sy = mapToItem(col, 0, m.y).y; onPositionChanged: m => b.grow = mapToItem(col, 0, m.y).y - sy; onReleased: { const n = w.snap15(b.grow); b.grow = 0; if (n) w.shift(b.modelData.e, 0, n); } }
                            }
                        }
                        Item { visible: w.same(col.d, w.today); y: w.mins * 0.8; width: parent.width; z: 4; Rectangle { width: parent.width; height: 1.5; color: w.hot } Rectangle { x: -4; y: -3; width: 8; height: 8; radius: 4; color: w.hot } }
                    }
                }
            }
            ScrollBar { flick: tf }
        }
    }
    function snap15(px) { return Math.round(px / 0.8 / 15) * 15; }
    // move an event by minutes and/or make it longer; a repeating event moves as a whole
    function shift(e, by, longer) { const s = new Date(+e.first), n = new Date(s.getFullYear(), s.getMonth(), s.getDate(), s.getHours(), s.getMinutes() + by), len = Math.max(15 * 60000, +e.end - +e.start + (longer ?? 0) * 60000); st.put(Object.assign({}, e, { start: n, end: new Date(+n + len) })); }

    EventSheet { id: es; store: st; win: w; onRemove: e => w.del(e) }
    Sheet {
        id: cs
        w: 340; property var c: null; property string col: "#0a84ff"
        title: c ? "Edit Calendar" : "New Calendar"
        function edit(x) { c = x; col = x ? x.color : "#30d158"; cn.text = x ? x.name : ""; open = true; cn.input.forceActiveFocus(); }
        function done() { if (!cn.text.trim()) return; st.putCalendar(cn.text, col, c ? c.name : ""); open = false; }
        Field { id: cn; width: parent.width; placeholder: "Name"; onAccepted: cs.done(); onEscaped: cs.close() }
        Row { spacing: 9; Repeater { model: ["#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#64d2ff", "#0a84ff", "#bf5af2", "#ff375f", "#ac8e68"]; Rectangle { required property string modelData; width: 24; height: 24; radius: 12; color: modelData; Rectangle { anchors { fill: parent; margins: -3 } radius: 15; color: "transparent"; border.width: 2; border.color: parent.modelData; visible: cs.col === parent.modelData } TapHandler { onTapped: cs.col = parent.modelData } } } }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: cs.close() } Btn { text: "Save"; primary: true; onClicked: cs.done() } }
    }
}
