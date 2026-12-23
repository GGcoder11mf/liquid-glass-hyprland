import QtQuick
import Kit
import "When.js" as When
Sheet {
    id: s
    property var store
    property var win
    property var e: ({ start: new Date(), end: new Date(), alarms: [], byDay: [] })
    signal remove(var e)
    dismissable: false          // a stray click must not lose what was typed
    Shortcut { sequence: "Escape"; enabled: s.open && !s.win.ask.open && !s.win.menu.open; onActivated: s.close() }
    Shortcut { sequence: "Ctrl+Return"; enabled: s.open && !s.win.ask.open; onActivated: s.save() }
    w: 440
    title: e.uid ? "Edit Event" : "New Event"
    readonly property bool h24: Os.prefs.clock24h ?? false
    // a repeating event is edited from its first occurrence
    function edit(x) { const n = Object.assign({}, x); if (x.uid && x.repeats) { const len = +x.end - +x.start; n.start = x.first; n.end = new Date(+x.first + len); } e = n; tt.text = x.title ?? ""; pl.text = x.place ?? ""; nt.text = x.notes ?? ""; ur.text = x.url ?? ""; err = ""; said = null; plain = x.uid || x.title ? null : n; fill(); open = true; tt.input.forceActiveFocus(); if (!x.uid) tt.input.selectAll(); }
    property string err: ""
    // "Lunch with Sam Friday at 1": the rest of the sheet follows what is typed, until something is changed by hand
    property var said: null
    property var plain: null
    function listen() {
        if (e.uid || !plain) return;
        const r = When.parse(tt.text, new Date(), !/^en_US|^C$/.test(Qt.locale().name));
        if (r.start && r.title) { said = r; e = Object.assign({}, e, { start: r.start, end: r.end, allDay: r.allDay, freq: r.freq, interval: r.interval, byDay: r.byDay }, r.alarms ? { alarms: r.alarms } : {}); fill(); err = ""; }
        else if (said) { said = null; e = Object.assign({}, plain); fill(); }
    }
    function literal() { plain = null; said = null; }
    function set(k, v) { const n = Object.assign({}, e); n[k] = v; e = n; }
    function lastDay() { return e.allDay ? new Date(e.end.getFullYear(), e.end.getMonth(), e.end.getDate() - 1) : e.end; }
    function fill() { sd.text = Qt.formatDate(e.start, "d MMM yyyy"); st.text = Qt.formatTime(e.start, h24 ? "HH:mm" : "h:mm AP"); ed.text = Qt.formatDate(lastDay(), "d MMM yyyy"); et.text = Qt.formatTime(e.end, h24 ? "HH:mm" : "h:mm AP"); }
    function pd(t) { t = t.trim().toLowerCase(); const now = new Date(); if (t === "today") return new Date(now.getFullYear(), now.getMonth(), now.getDate()); if (t === "tomorrow") return new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1); let m = t.match(/^(\d{4})-(\d+)-(\d+)$/); if (m) return new Date(+m[1], m[2] - 1, +m[3]); m = t.match(/^(\d{1,2})[\s.\/-]+([a-z]+|\d{1,2})[a-z]*(?:[\s.,\/-]+(\d{2,4}))?$/) ?? (() => { const k = t.match(/^([a-z]+)\s+(\d{1,2})(?:[\s,]+(\d{2,4}))?$/); return k ? [k[0], k[2], k[1], k[3]] : null; })(); if (!m) return null; const mo = /^\d/.test(m[2]) ? m[2] - 1 : ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"].indexOf(m[2].slice(0, 3)); if (mo < 0 || mo > 11 || m[1] < 1 || m[1] > 31) return null; let y = m[3] ? +m[3] : now.getFullYear(); if (y < 100) y += 2000; const d = new Date(y, mo, +m[1]); return d.getMonth() === mo ? d : null; }
    function pt(t) { const m = t.trim().toLowerCase().match(/^(\d{1,2})(?:[:.](\d{2}))?\s*(a|p)?m?$/); if (!m) return -1; let h = +m[1]; if (m[3] === "p" && h < 12) h += 12; if (m[3] === "a" && h === 12) h = 0; const n = +(m[2] ?? 0); return h < 24 && n < 60 ? h * 60 + n : -1; }
    function read() {
        const a = pd(sd.text), b = pd(ed.text), x = e.allDay ? 0 : pt(st.text), y = e.allDay ? 0 : pt(et.text);
        if (!a || !b) { err = "I don’t understand that date. Try “24 Dec 2026”."; return false; }
        if (x < 0 || y < 0) { err = "I don’t understand that time. Try “14:30” or “2:30 pm”."; return false; }
        const len = +e.end - +e.start, n = Object.assign({}, e);
        n.start = new Date(a.getFullYear(), a.getMonth(), a.getDate(), 0, x); n.end = e.allDay ? new Date(b.getFullYear(), b.getMonth(), b.getDate() + 1) : new Date(b.getFullYear(), b.getMonth(), b.getDate(), 0, y);
        if (+n.end < +n.start) n.end = new Date(+n.start + Math.max(len, 0));       // moving the start keeps the length
        err = ""; e = n; fill(); return true;
    }
    function save() { if (!read()) return; store.put(Object.assign({}, e, { title: (said ? said.title[0].toUpperCase() + said.title.slice(1) : tt.text.trim()) || "New Event", place: pl.text.trim() || (said ? said.place : ""), notes: nt.text, url: ur.text.trim() })); Os.setSetting("cal", e.cal); open = false; }
    component L: Txt { width: 74; height: 28; horizontalAlignment: Text.AlignRight; rightPadding: 2; color: Theme.text2; font.pixelSize: 12 }
    component Pick: Hover { id: p; property string t; property color dot: "transparent"; height: 28; width: tx.implicitWidth + 38 + (dot.a ? 16 : 0); color: hovered ? Theme.fillHover : Theme.fill; Rectangle { visible: p.dot.a > 0; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: p.dot } Txt { id: tx; x: p.dot.a ? 26 : 10; height: 28; text: p.t } Sym { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } text: "unfold_more"; size: 16; color: Theme.text2 } }
    Field { id: tt; width: parent.width; height: 34; input.font.pixelSize: 16; input.font.weight: Font.DemiBold; placeholder: s.e.uid ? "Title" : "Lunch with Sam Friday at 1"; input.onTextEdited: s.listen(); onAccepted: s.save(); onEscaped: s.close() }
    Item {
        visible: s.said !== null; width: parent.width; height: 24
        Row { x: 6; spacing: 7; anchors.verticalCenter: parent.verticalCenter; Sym { anchors.verticalCenter: parent.verticalCenter; text: "auto_awesome"; size: 14; color: Theme.accent } Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, s.w - 130); elide: Text.ElideRight; font.pixelSize: 12; text: s.said ? s.said.title + " · " + When.tell(s.said, s.h24) : "" } }
        IconBtn { anchors.right: parent.right; width: 22; height: 22; size: 14; icon: "close"; tip: "Keep the title as typed"; onClicked: { const p = s.plain; s.literal(); s.e = Object.assign({}, p); s.fill(); } }
    }
    Row { spacing: 10; L { text: "Calendar" } Pick { id: cp; readonly property var c: s.store ? s.store.calendars.find(x => x.name === s.e.cal) : null; t: s.e.cal ?? ""; dot: c ? c.color : "gray"; onClicked: s.win.menu.popupAt(cp, s.store.calendars.map(c => ({ text: c.name, color: c.color, action: () => s.set("cal", c.name) }))) } Item { width: 20; height: 1 } Txt { height: 28; text: "All day"; color: Theme.text2; font.pixelSize: 12 } Toggle { y: 5; checked: !!s.e.allDay; onToggled: v => { const n = Object.assign({}, s.e), a = n.start; n.allDay = v; if (v) { n.start = new Date(a.getFullYear(), a.getMonth(), a.getDate()); n.end = new Date(a.getFullYear(), a.getMonth(), a.getDate() + 1); } else { n.start = new Date(a.getFullYear(), a.getMonth(), a.getDate(), 9); n.end = new Date(+n.start + 3600000); } s.e = n; s.fill(); } } }
    Row { spacing: 10; L { text: "Starts" } Field { id: sd; input.onTextEdited: s.plain = null; width: 130; onEscaped: s.close(); input.onEditingFinished: s.read(); onAccepted: s.save() } Field { id: st; input.onTextEdited: s.plain = null; visible: !s.e.allDay; width: 96; onEscaped: s.close(); input.onEditingFinished: s.read(); onAccepted: s.save() } }
    Row { spacing: 10; L { text: "Ends" } Field { id: ed; input.onTextEdited: s.plain = null; width: 130; onEscaped: s.close(); input.onEditingFinished: s.read(); onAccepted: s.save() } Field { id: et; input.onTextEdited: s.plain = null; visible: !s.e.allDay; width: 96; onEscaped: s.close(); input.onEditingFinished: s.read(); onAccepted: s.save() } }
    Txt { visible: s.err !== ""; text: s.err; color: Theme.red; font.pixelSize: 12; width: parent.width }
    Row { spacing: 10; L { text: "Repeats" }
        Pick { id: rp; t: { const f = s.e.freq ?? "", n = s.e.interval ?? 1; const u = ({ daily: "day", weekly: "week", monthly: "month", yearly: "year" })[f]; return !f ? "Never" : f === "weekly" && (s.e.byDay ?? []).join("") === "12345" ? "Every weekday" : n > 1 ? `Every ${n} ${u}s` : `Every ${u}`; }
            onClicked: { const r = (f, i, b) => { s.e = Object.assign({}, s.e, { freq: f, interval: i, byDay: b ?? [], count: 0 }); }; s.win.menu.popupAt(rp, [{ text: "Never", action: () => r("", 1) }, { text: "Every day", action: () => r("daily", 1) }, { text: "Every weekday", action: () => r("weekly", 1, [1, 2, 3, 4, 5]) }, { text: "Every week", action: () => r("weekly", 1) }, { text: "Every 2 weeks", action: () => r("weekly", 2) }, { text: "Every month", action: () => r("monthly", 1) }, { text: "Every 3 months", action: () => r("monthly", 3) }, { text: "Every year", action: () => r("yearly", 1) }]); } }
        Pick { id: up; visible: !!s.e.freq; t: s.e.until ? "until " + Qt.formatDate(new Date(s.e.until + "T00:00"), "d MMM yyyy") : "forever"; onClicked: { const u = (m) => { const a = s.e.start, d = new Date(a.getFullYear(), a.getMonth() + m, a.getDate()); s.set("until", Qt.formatDate(d, "yyyy-MM-dd")); }; s.win.menu.popupAt(up, [{ text: "Forever", action: () => s.set("until", "") }, { text: "For 1 month", action: () => u(1) }, { text: "For 3 months", action: () => u(3) }, { text: "For 6 months", action: () => u(6) }, { text: "For 1 year", action: () => u(12) }, { text: "Until a date…", action: () => s.win.ask.show({ title: "Repeat until", field: Qt.formatDate(s.e.start, "d MMM yyyy"), buttons: [{ text: "Cancel", cancel: true }, { text: "Set", primary: true, action: v => { const d = s.pd(v); if (d) s.set("until", Qt.formatDate(d, "yyyy-MM-dd")); } }] }) }]); } } }
    Row { spacing: 10; L { text: "Reminder" }
        Pick { id: al; readonly property var names: ({ 0: "When it starts", 5: "5 minutes before", 15: "15 minutes before", 30: "30 minutes before", 60: "1 hour before", 120: "2 hours before", 1440: "1 day before", 2880: "2 days before", 10080: "1 week before" }); t: { const a = s.e.alarms ?? []; return a.length === 0 ? "None" : a.map(m => names[m] ?? m + " minutes before").join(", "); }
            width: Math.min(300, implicitWidth); implicitWidth: 300
            onClicked: s.win.menu.popupAt(al, [{ text: "None", action: () => s.set("alarms", []) }].concat(Object.keys(names).map(Number).sort((a, b) => a - b).map(m => ({ text: names[m], checked: (s.e.alarms ?? []).includes(m), action: () => { const a = s.e.alarms ?? []; s.set("alarms", a.includes(m) ? a.filter(x => x !== m) : a.concat([m]).sort((x, y) => x - y)); } })))) } }
    Row { spacing: 10; L { text: "Place" } Field { id: pl; width: 310; placeholder: "Add a place"; onAccepted: s.save(); onEscaped: s.close() } }
    Row { spacing: 10; L { text: "Link" } Field { id: ur; width: ur.text.startsWith("http") ? 274 : 310; placeholder: "Add a link"; onAccepted: s.save(); onEscaped: s.close() } IconBtn { visible: ur.text.startsWith("http"); icon: "open_in_new"; tip: "Open link"; onClicked: Os.open(ur.text) } }
    Row { spacing: 10; L { text: "Notes" } Rectangle { width: 310; height: 64; radius: 8; color: Theme.fill; clip: true; Flickable { anchors { fill: parent; margins: 8 } contentHeight: nt.implicitHeight; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds; TextEdit { id: nt; width: parent.width; height: Math.max(implicitHeight, 48); wrapMode: TextEdit.Wrap; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; selectByMouse: true; selectionColor: Theme.accent; Keys.onEscapePressed: s.close(); Keys.onTabPressed: tt.input.forceActiveFocus() } } } }
    Item { width: parent.width; height: 34; Btn { visible: !!s.e.uid; y: 6; text: "Delete"; danger: true; onClicked: { s.open = false; s.remove(s.e); } } Row { y: 6; anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: s.close() } Btn { text: s.e.uid ? "Save" : "Add"; primary: true; onClicked: s.save() } } }
}
