import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Spotlight: a glass search capsule and, below it, a separate glass results panel.
// Apps · Calculator (qalc) · Actions and the menus of the app in front · Files (fd, ~) · Web search.
// The four round buttons (⌃1 … ⌃4) narrow it to apps, recent files, actions or the clipboard history.
// ↑↓ select, ↩ open or paste, ⎋ back / close. In the clipboard ⇧↩ only copies and ⌃⌫ forgets the entry.
Scope {
    id: sp
    readonly property bool open: Shell.overlay === "spotlight"
    property string query: ""
    property int current: 0
    property string calc: ""
    property bool ratesAsked: false
    property var files: []
    readonly property real fieldW: 500
    readonly property real fullW: fieldW + modes.length * (fieldH + 8)
    readonly property string mode: Shell.spotMode
    readonly property var modes: [{ id: "apps", icon: "apps", name: "Applications" }, { id: "files", icon: "folder", name: "Files" }, { id: "actions", icon: "bolt", name: "Actions" }]
        .concat(Prefs.spotClip ? [{ id: "clip", icon: "content_paste", name: "Clipboard" }] : [])
    onModeChanged: { current = 0; if (mode === "files") recent.running = true; else if (mode === "clip") clipList.running = true; }
    readonly property real fieldH: 56
    readonly property real top: Math.round((Shell.screen?.height ?? 1080) * 0.22)

    onOpenChanged: {
        query = ""; calc = ""; files = []; current = 0;
        if (open) field.text = "";
        else modeOff.restart();
    }

    Timer { id: modeOff; interval: 200; onTriggered: if (!sp.open) Shell.spotMode = "" }      // once the glass is gone

    // key: typed on its own it goes straight to the top ("dm" → dark mode)
    readonly property var actions: [
        { key: "sv", text: "Start Screen Saver", icon: "nights_stay", run: () => Saver.start() },
        { key: "ls", text: "Lock Screen", icon: "lock", run: () => Quickshell.execDetached(["loginctl", "lock-session"]) },
        { key: "sl", text: "Sleep", icon: "bedtime", run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { key: "rs", text: "Restart…", icon: "restart_alt", run: () => Shell.confirm("restart") },
        { key: "sd", text: "Shut Down…", icon: "power_settings_new", run: () => Shell.confirm("shutdown") },
        { key: "lo", text: "Log Out…", icon: "logout", run: () => Shell.confirm("logout") },
        { key: "st", text: "System Settings", icon: "settings", run: () => Shell.openSettings("") },
        { key: "dm", text: "Toggle Dark Mode", icon: "contrast", run: () => Prefs.dark = !Prefs.dark },
        { key: "ns", text: "Toggle Night Shift", icon: "wb_twilight", run: () => Shell.setNightShift(!Prefs.nightShift) },
        { key: "tm", text: "Toggle Tiling Mode", icon: "grid_view", run: () => Shell.setTiling(!Prefs.tiling) },
        { key: "dnd", text: "Toggle Do Not Disturb", icon: "dark_mode", run: () => Focus.set(Prefs.focus === "dnd" ? "" : "dnd", 0, "me") },
        { key: "mc", text: "Mission Control", icon: "view_quilt", run: () => Shell.toggleOverlay("mission") },
        { key: "lp", text: "Launchpad", icon: "apps", run: () => Shell.toggleOverlay("launchpad") },
        { key: "et", text: "Empty Trash…", icon: "delete", run: () => Shell.confirm("trash") },
        { key: "ss", text: "Take Screenshot", icon: "screenshot_region", run: () => Cap.show("shot-area") },
        { key: "sr", text: Cap.recording ? "Stop Recording" : "Record the Screen", icon: Cap.recording ? "stop_circle" : "screen_record", run: () => { if (Cap.recording) Cap.stop(); else Cap.show("rec-screen"); } },
        { key: "pc", text: "Pick Colour", icon: "colorize", run: () => Shell.run("sleep 0.3; hyprpicker -a -f hex") },
        { key: "ks", text: "Keyboard Shortcuts", icon: "keyboard", run: () => Shell.openSettings("keyboard") },
        { key: "tm", text: Backup.set ? "Back Up Now" : "Time Machine Settings", icon: "history", run: () => Backup.set ? Backup.start(true) : Shell.openSettings("timemachine") },
        { key: "ok", text: "On-Screen Keyboard", icon: "keyboard", run: () => Prefs.keyPanel = !Prefs.keyPanel },
        { key: "qn", text: "Quick Note", icon: "edit_note", run: () => Shell.run("\"$HOME/.local/bin/rice-suite\" notes --new") },
        { key: "ct", text: "Copy Text from Screen", icon: "text_fields", run: () => Shell.run("sleep 0.3; exec " + Menus.filesCmd.replace("files.sh", "ocr.sh")) },
        { key: "dt", text: "Show Desktop", icon: "desktop_windows", run: () => Windows.showDesktop() },
        { key: "ew", text: "Edit Widgets", icon: "widgets", run: () => Shell.widgetEdit = true },
        { key: "nw", text: "Next Wallpaper", icon: "wallpaper", run: () => Wall.next() },
        { key: "cg", text: "Switch Clear and Tinted Glass", icon: "blur_on", run: () => Prefs.glassStyle = Prefs.glassStyle === "clear" ? "tinted" : "clear" },
        { key: "mu", text: "Mute or Unmute Sound", icon: "volume_off", run: () => Audio.toggleMute() },
        { key: "pp", text: "Play or Pause", icon: "play_pause", run: () => Media.toggle() }
    ].concat(Focus.modes.filter(m => m.id !== "dnd").map(m => ({ key: "", text: (Prefs.focus === m.id ? "Turn Off " : "Turn On ") + m.name + " Focus", icon: m.icon, run: () => Focus.set(Prefs.focus === m.id ? "" : m.id, 0, "me") }))).concat(!Prefs.spotClip ? [] : [{ key: "cc", text: "Clear Clipboard History", icon: "delete_sweep", run: () => { clips = []; Quickshell.execDetached(["sh", "-c", 'cliphist wipe; [ -d "$1" ] && find "$1" -maxdepth 1 -type f -delete', "wipe", clipDir]); } }])

    // every command in the menus of the app in front
    readonly property var commands: {
        if (!open || !Prefs.spotMenus || !Windows.activeClass) return [];
        const out = [], walk = (items, path) => { for (const i of items ?? []) {
            if (i.sub) walk(i.sub, path + " › " + i.text);
            else if (i.text && i.action && i.enabled !== false) out.push({ text: i.text, icon: i.icon ?? "menu_open", sub: Menus.appName + " › " + path, run: i.action });
        } };
        for (const t of ["File", "Edit", "View", "Window"]) walk(Menus.items(t), t);
        return out;
    }
    function hits(list: var, q: string): var {
        if (!q) return list;
        const starts = [], rest = [];
        for (const a of list) {
            const t = a.text.toLowerCase();
            if (a.key === q || t.startsWith(q)) starts.push(a); else if (t.split(/\s+/).some(w => w.startsWith(q)) || t.includes(q)) rest.push(a);
        }
        return starts.concat(rest);
    }
    function row(a: var, section: var): var { return { section: section, title: a.text, sub: a.sub ?? "", sym: a.icon, key: a.key ?? "", run: a.run }; }
    function appRow(e: var, section: var): var { return { section: section, title: Apps.label(e), sub: Apps.label(e) !== e.name ? e.name : e.genericName || e.comment || "", icon: Apps.icon(e.id), run: () => Apps.launch(e) }; }
    function fileRow(f: string, section: var): var { return { section: section, title: f.replace(/\/$/, "").split("/").pop(), sub: f.replace(Quickshell.env("HOME"), "~"), sym: f.endsWith("/") ? "folder" : "description", run: () => Menus.open(f) }; }

    // clipboard history (cliphist): newest first; pictures get a thumbnail, kept in memory-backed /run only
    property var clips: []
    property int clipShots: 0
    property bool onlyCopy: false
    readonly property string clipDir: Quickshell.env("XDG_RUNTIME_DIR") + "/macos-clips" + (Quickshell.env("MACOS_TEST") ? "-test" : "")
    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector { onStreamFinished: {
            sp.clips = text.split("\n").filter(l => l).slice(0, 300).map(l => { const i = l.indexOf("\t"), t = l.slice(i + 1), m = t.match(/^\[\[ binary data (.+?) (png|jpe?g|gif|bmp|webp|tiff) (\d+)x(\d+) \]\]$/); return { id: l.slice(0, i), text: t, line: l, pic: m ? m[3] + " × " + m[4] : "" }; });
            const pics = sp.clips.filter(c => c.pic).slice(0, 24).map(c => c.id);
            if (pics.length) { clipPics.command = ["sh", "-c", 'mkdir -p -m 700 "$1"; d=$1; shift; for i; do [ -s "$d/$i" ] || cliphist decode "$i" > "$d/$i"; done', "clips", sp.clipDir, ...pics]; clipPics.running = true; }
        } }
    }
    Process { id: clipPics; onExited: sp.clipShots++ }
    Process { id: clipPut; onExited: (code) => { if (code === 0 && !sp.onlyCopy) pasteIn.restart(); } }
    Timer { id: pasteIn; interval: 90; onTriggered: Menus.sendKeys(/^(foot|kitty|alacritty|org\.kde\.konsole|com\.mitchellh\.ghostty|org\.wezfurlong\.wezterm)/i.test(Windows.activeClass) ? "CTRL SHIFT" : "CTRL", "V") }
    function forget(i: int): void {
        const c = results[i]?.clip;
        if (!c) return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete; rm -f "$2"', "forget", c.line, clipDir + "/" + c.id]);
        clips = clips.filter(x => x.id !== c.id);
    }
    readonly property var clipRows: mode !== "clip" ? [] : clips.filter(c => c.text.toLowerCase().includes(query.trim().toLowerCase())).slice(0, 60).map((c, i) => ({
        section: i === 0 ? "Clipboard" : undefined, clip: c, title: c.pic ? "Picture" : c.text.trim(), sub: c.pic, pic: c.pic && clipShots > 0 ? "file://" + clipDir + "/" + c.id : "",
        sym: /^https?:\/\/\S+$/.test(c.text) ? "link" : /^#[0-9a-f]{6}$/i.test(c.text.trim()) ? "palette" : "notes", tint: /^#[0-9a-f]{6}$/i.test(c.text.trim()) ? c.text.trim() : "",
        run: () => { clipPut.command = ["sh", "-c", 'cliphist decode "$1" | wl-copy', "put", c.id]; clipPut.running = true; } }))

    property var recents: []
    Process {
        id: recent
        command: ["sh", "-c", 'cd "$HOME"; for d in Desktop Documents Downloads Pictures Videos Music; do [ -d "$d" ] && set -- "$@" "$HOME/$d"; done; [ $# -gt 0 ] && fd -t f --changed-within 60d --max-depth 4 -E node_modules -0 . "$@" | xargs -0 -r stat -c "%Y %n" | sort -rn | head -14 | cut -d" " -f2-', "recent"]
        stdout: StdioCollector { onStreamFinished: sp.recents = text.trim() ? text.trim().split("\n") : [] }
    }

    // flat result list: { section?, title, sub, icon (theme) | sym (symbol), run }
    readonly property var results: {
        const q = query.trim(), low = q.toLowerCase(), first = (i, t) => i === 0 ? t : undefined;
        if (mode === "clip") return clipRows;
        if (mode === "apps") return (q ? Apps.search(q, 30) : Apps.list.slice().sort((a, b) => (Prefs.launches[b.id] ?? 0) - (Prefs.launches[a.id] ?? 0))).slice(0, 40).map((e, i) => appRow(e, first(i, q ? "Applications" : "Most Used")));
        if (mode === "files") return (q.length >= 2 ? files : recents).map((f, i) => fileRow(f, first(i, q.length >= 2 ? "Files" : "Recent")));
        if (mode === "actions") return hits(actions, low).map((a, i) => row(a, first(i, "Actions"))).concat(hits(commands, low).slice(0, 30).map((a, i) => row(a, first(i, Menus.appName))));
        if (!q) return [];
        const out = [];
        const quick = Prefs.spotSystem ? actions.find(a => a.key === low) : null;
        if (quick) out.push(row(quick, "Quick Key"));
        hits(Chains.list.map(s => ({ text: s.name, icon: s.icon, sub: "Shortcut", run: () => Chains.run(s.id) })), low).slice(0, 3).forEach((a, i) => out.push(row(a, first(i, "Shortcuts"))));
        const nt = q.match(/^(?:note|qn)\s+(.+)$/i);
        if (nt) out.push({ section: "Notes", title: "New note: “" + nt[1] + "”", sub: "", sym: "edit_note", run: () => Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", "notes", "--new", nt[1]]) });
        const vm = q.match(/^(?:vol|volume)\s+(\d{1,3})\s*%?$/i);
        if (vm) out.push({ section: "Sound", title: "Set the volume to " + Math.min(100, vm[1]) + "%", sub: "", sym: "volume_up", run: () => Audio.setVolume(Math.min(100, vm[1]) / 100) });
        const tm = q.trim().match(/^timer\s+(\d+(?:\.\d+)?)\s*(s|sec|seconds?|m|min|minutes?|h|hours?)?\s*(.*)$/i);
        if (tm) { const u = (tm[2] ?? "m")[0].toLowerCase(), sec = Number(tm[1]) * (u === "s" ? 1 : u === "h" ? 3600 : 60); out.push({ section: "Timer", title: "Start a " + tm[1] + (u === "s" ? " second" : u === "h" ? " hour" : " minute") + " timer", sub: tm[3] || "Shown in the Dynamic Island", sym: "timer", run: () => Shell.startTimer(sec, tm[3] ?? "") }); }
        const wh = q.length > 5 && /\s/.test(q) ? Reminders.parse(q) : null;
        if (wh?.title && (wh.start || wh.remind)) {
            const ev = { title: "Event “" + Reminders.up(wh.title) + "”", sub: Reminders.say(wh, false), sym: "event", run: () => { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", "calendar", "--add", JSON.stringify(Object.assign({ title: Reminders.up(wh.title), start: +wh.start, end: +wh.end, allDay: wh.allDay, freq: wh.freq, interval: wh.interval, byDay: wh.byDay, place: wh.place }, wh.alarms ? { alarms: wh.alarms } : {}))]); Shell.islandEvent("event", Reminders.up(wh.title), Reminders.say(wh, true), "transparent"); } };
            const re = { title: "Reminder “" + Reminders.up(wh.title) + "”", sub: wh.start ? Reminders.say(wh, true) : "", sym: "checklist", run: () => { Reminders.put(wh, q); Shell.islandEvent("checklist", Reminders.up(wh.title), Reminders.say(wh, true) || "Reminder added", "transparent"); } };
            const l = !wh.start ? [re] : wh.remind ? [re, ev] : [ev, re]; l[0].section = "Add"; out.push(...l);
        }
        const mo = Prefs.spotCalc ? Words.money(q) : null, hs = mo ? Words.history[mo.from + mo.to] : null;
        if (hs?.length > 1) {
            const last = hs[hs.length - 1], ch = (last / hs[0] - 1) * 100, nf = v => Number(v).toLocaleString(Qt.locale("en_US"), "f", v < 1 ? 4 : 2);
            out.push({ section: "Currency", title: nf(mo.n * last) + " " + mo.to, sub: "1 " + mo.from + " = " + nf(last) + "  ·  3 months " + (ch < 0 ? "−" : "+") + Math.abs(ch).toFixed(1) + " %", sym: "currency_exchange", chart: hs, run: () => Quickshell.execDetached(["wl-copy", String(Math.round(mo.n * last * 100) / 100)]) });
        } else if (calc !== "" && Prefs.spotCalc) out.push({ section: "Calculator", title: calc, sub: q + " =", sym: "calculate", run: () => Quickshell.execDetached(["wl-copy", calc]) });
        Apps.search(q, 6).forEach((e, i) => out.push(appRow(e, first(i, "Applications"))));
        if (Prefs.spotSystem) hits(actions, low).filter(a => a !== quick).slice(0, 4).forEach((a, i) => out.push(row(a, first(i, "Actions"))));
        if (low.length >= 2) hits(commands, low).slice(0, 3).forEach((a, i) => out.push(row(a, first(i, Menus.appName))));
        const dq = sp.dictWord(q), en = Words.spot.entry, dg = dq && en?.asked?.toLowerCase() === dq.toLowerCase() ? en.groups[0] : null;
        if (dg) (/^def/i.test(q) ? out.unshift.bind(out) : out.push.bind(out))({ section: "Dictionary", title: en.word, sub: dg.pos, long: dg.senses[0].text, sym: "menu_book", run: () => Shell.lookUp(dq) });
        const em = q.match(/^(?:emoji|:)\s*(.+?):?$/i), ems = em ? Emoji.search(em[1], 12) : low.length >= 3 ? Emoji.search(q, 40).filter(e => e[1].toLowerCase().split(/[\s:,-]+/).includes(low)).slice(0, 3) : [];
        (em ? out.unshift.bind(out) : out.push.bind(out))(...ems.map((e, i) => { const s = Emoji.toned(e, Prefs.emojiTone); return { section: first(i, "Emoji & Symbols"), title: e[1][0].toUpperCase() + e[1].slice(1), sub: "", sym: "mood", glyph: s, run: () => { Emoji.use(s); Typer.insert(s); } }; }));
        if (Prefs.spotFiles) files.slice(0, 5).forEach((f, i) => out.push(fileRow(f, first(i, "Files"))));
        const engines = { duckduckgo: "https://duckduckgo.com/?q=", google: "https://www.google.com/search?q=", bing: "https://www.bing.com/search?q=",
            brave: "https://search.brave.com/search?q=", startpage: "https://www.startpage.com/do/search?q=" };
        const engine = engines[Prefs.searchEngine] ?? engines.duckduckgo;
        if (Prefs.spotWeb) out.push({ section: "Web", title: "Search the web for “" + q + "”", sub: "", sym: "travel_explore", run: () => Quickshell.execDetached(["xdg-open", engine + encodeURIComponent(q)]) });
        return out;
    }
    function dictWord(q: string): string { const d = q.trim().match(/^(?:define|def|meaning of)\s+(.{2,40})$/i); return d ? d[1] : /^[a-z][a-z'-]{2,30}$/i.test(q.trim()) ? q.trim() : ""; }
    property var shownResults: []           // stays on the glass while that flows away
    onResultsChanged: { if (results.length) shownResults = results; current = Math.min(current, Math.max(0, results.length - 1)); }

    function activate(i) {
        const r = results[i];
        if (!r) return;
        Shell.closeAll();
        r.run();
    }

    IpcHandler {
        target: "spotlight"
        function mode(m: string): void { Shell.spotlight(m); }
        function search(q: string): void { if (!sp.open) Shell.toggleOverlay("spotlight"); field.text = q; }
    }

    // ── calculator + files (debounced) ──
    Timer {
        id: debounce
        interval: 120
        onTriggered: {
            const q = sp.query.trim();
            Words.spot.look(sp.mode === "" ? sp.dictWord(q) : "");
            const mo = sp.mode === "" && Prefs.spotCalc ? Words.money(q) : null; if (mo) Words.rates(mo.from, mo.to);
            if (/^[=]|^[\d\s.,+\-*/^%()]+$|\b(sqrt|sin|cos|tan|log|pi|to|in)\b|\d\s*[a-z]+\s+(to|in)\s/i.test(q) && /\d|pi/.test(q)) {
                if (!sp.ratesAsked) { sp.ratesAsked = true; Quickshell.execDetached(["qalc", "-t", "-e", "1"]); }     // currency rates refresh in the background
                calcProc.command = ["qalc", "-t", q.replace(/^=/, "").replace(/\b(to|in)\s+(?!(hex|bin|oct|dec|base|roman|fraction|mixed|utc|time|bases|calendars|factors)\b)(?=[^\s\d-])/i, "to -")];
                calcProc.running = false; calcProc.running = true;
            } else sp.calc = "";
            if (q.length >= 2) {
                fileProc.command = ["fd", "--max-results", sp.mode === "files" ? "40" : "5", "--max-depth", sp.mode === "files" ? "8" : "5", "-i", "--exclude", ".*", "--", q, Quickshell.env("HOME")];
                fileProc.running = false; fileProc.running = true;
            } else sp.files = [];
        }
    }
    Process {
        id: calcProc
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                sp.calc = t && !/error|warning|unrecogni[sz]ed/i.test(t) && t !== sp.query.trim() ? t : "";
            }
        }
    }
    Process {
        id: fileProc
        stdout: StdioCollector { onStreamFinished: sp.files = text.trim() ? text.trim().split("\n") : [] }
    }

    // ── search field ──
    PanelWindow {
        id: fieldWin
        screen: Shell.screen
        visible: sp.open
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-spotlight:pill:clear"
        WlrLayershell.keyboardFocus: sp.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        margins { top: sp.top; left: Math.round((screen.width - sp.fullW) / 2) }
        implicitWidth: sp.fieldW
        implicitHeight: sp.fieldH
        color: "transparent"

        Glass {
            anchors.fill: parent
            radius: height / 2
            tint: Theme.glassThick
            Sym {
                id: glass
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: sp.modes.find(m => m.id === sp.mode)?.icon ?? "search"
                size: 24
                color: Theme.text2
            }
            TextInput {
                id: field
                anchors.left: glass.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.display
                font.pixelSize: 22
                font.weight: Font.Normal
                color: Theme.text
                selectionColor: Qt.alpha(Theme.accent, 0.5)
                selectedTextColor: Theme.text
                clip: true
                focus: sp.open
                onTextChanged: { sp.query = text; sp.current = 0; debounce.restart(); }
                Txt {
                    anchors.fill: parent
                    visible: field.text === ""
                    text: sp.mode === "clip" ? "Search the clipboard" : sp.mode ? "Search " + (sp.modes.find(m => m.id === sp.mode)?.name ?? "").toLowerCase() : "Spotlight Search"
                    font.family: Theme.display
                    font.pixelSize: 22
                    color: Theme.text3
                }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (field.text) field.text = ""; else if (sp.mode) Shell.spotMode = ""; else Shell.closeAll(); }
                    else if (e.key === Qt.Key_Backspace && field.text === "" && sp.mode) Shell.spotMode = "";
                    else if ((e.modifiers & Qt.ControlModifier) && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + sp.modes.length) { const m = sp.modes[e.key - Qt.Key_1].id; Shell.spotMode = sp.mode === m ? "" : m; }
                    else if (sp.mode === "clip" && (e.key === Qt.Key_Delete || (e.key === Qt.Key_Backspace && (e.modifiers & Qt.ControlModifier)))) sp.forget(sp.current);
                    else if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) sp.current = Math.min(sp.results.length - 1, sp.current + 1);
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) sp.current = Math.max(0, sp.current - 1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { sp.onlyCopy = (e.modifiers & Qt.ShiftModifier) !== 0; sp.activate(sp.current); }
                    else return;
                    e.accepted = true;
                }
            }
        }
    }

    // ── results ──
    GlassHost {
        name: "spotres"; uid: 20
        keys: WlrKeyboardFocus.None
        radius: Theme.radiusPanel
        origin: 0.5
        shown: sp.open && sp.results.length > 0
        readonly property real sw: screen?.width ?? 1920
        want: Qt.rect(Math.round((sw - sp.fullW) / 2), sp.top + sp.fieldH + 8, sp.fullW, list.height + 16)

        ListView {
            id: list
            x: 8; y: 8
            width: parent.width - 16
            height: Math.min(460, Math.max(150, Shell.keysTop - sp.top - sp.fieldH - 34), sp.shownResults.reduce((a, r, i) => a + sp.rowH(r) + sp.headH(r, i), 0))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sp.shownResults
            currentIndex: sp.current
            highlightMoveDuration: Prefs.reduceMotion ? 0 : 110
            highlightResizeDuration: 0
            preferredHighlightBegin: 0; preferredHighlightEnd: height
            highlightRangeMode: ListView.ApplyRange
            cacheBuffer: 400
            delegate: Column {
                id: res
                required property var modelData
                required property int index
                width: list.width
                Txt {
                    visible: res.modelData.section !== undefined
                    height: sp.headH(res.modelData, res.index)
                    leftPadding: 12; bottomPadding: 4
                    verticalAlignment: Text.AlignBottom
                    text: res.modelData.section ?? ""
                    font.pixelSize: Theme.textSm
                    font.weight: Font.DemiBold
                    color: Theme.text2
                }
                Rectangle {
                    id: row
                    readonly property bool sel: sp.current === res.index
                    readonly property color ink: sel ? Theme.accentInk : Theme.text
                    width: parent.width
                    height: sp.rowH(res.modelData)
                    radius: 10
                    color: sel ? Theme.accent : "transparent"
                    Item {
                        id: ic
                        x: 10
                        width: res.modelData.pic ? 84 : 28; height: res.modelData.pic ? 52 : 28
                        anchors.verticalCenter: parent.verticalCenter
                        IconImage { anchors.fill: parent; visible: !!res.modelData.icon; source: res.modelData.icon ?? ""; mipmap: true }
                        ClippingRectangle {
                            anchors.fill: parent; visible: !!res.modelData.pic; radius: 7; color: Theme.fill
                            Image { anchors.fill: parent; source: res.modelData.pic ?? ""; sourceSize: Qt.size(168, 104); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
                        }
                        Rectangle { anchors.centerIn: parent; visible: !!res.modelData.tint; width: 22; height: 22; radius: 11; color: res.modelData.tint || "transparent"; border.width: 1; border.color: Qt.alpha(row.ink, 0.3) }
                        Text { anchors.centerIn: parent; visible: !!res.modelData.glyph; text: res.modelData.glyph ?? ""; font.pixelSize: 22; font.family: "Noto Color Emoji"; color: row.ink }
                        Sym { anchors.centerIn: parent; visible: !res.modelData.glyph && !res.modelData.icon && !res.modelData.pic && !res.modelData.tint; text: res.modelData.sym ?? ""; size: 22; color: row.ink }
                    }
                    Txt {
                        id: t
                        anchors.left: ic.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: res.modelData.long ? -10 : 0
                        width: Math.min(implicitWidth, parent.width * (res.modelData.sub ? 0.6 : 0.82))
                        maximumLineCount: 1
                        text: res.modelData.title
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.textLg - 1
                        font.weight: Font.Medium
                        color: row.ink
                    }
                    Txt {
                        anchors.left: t.right
                        anchors.leftMargin: 10
                        anchors.right: badge.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: t.verticalCenter
                        textFormat: Text.PlainText
                        text: res.modelData.sub ? "— " + res.modelData.sub : ""
                        color: row.sel ? Qt.alpha(Theme.accentInk, 0.75) : Theme.text2
                    }
                    Txt { visible: !!res.modelData.long; x: t.x; y: t.y + t.height + 2; width: parent.width - x - 14; maximumLineCount: 1; elide: Text.ElideRight; textFormat: Text.PlainText; text: res.modelData.long ?? ""; color: row.sel ? Qt.alpha(Theme.accentInk, 0.8) : Theme.text2 }
                    Loader {
                        active: !!res.modelData.chart
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        width: 200; height: 60
                        sourceComponent: Spark { values: res.modelData.chart; ink: row.sel ? Theme.accentInk : values[values.length - 1] >= values[0] ? Theme.green : Theme.red }
                    }
                    Rectangle {
                        id: badge
                        visible: width > 0
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: k.text ? k.implicitWidth + 14 : 0; height: 20; radius: 6
                        color: Qt.alpha(row.ink, 0.12)
                        Txt { id: k; anchors.centerIn: parent; text: res.modelData.clip ? (row.sel ? "↩ Paste" : "") : (res.modelData.key ?? "").toUpperCase(); font.pixelSize: Theme.textSm; color: Qt.alpha(row.ink, 0.8) }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // a list sliding under a resting pointer selects nothing
                        onPositionChanged: m => { const p = mapToGlobal(m.x, m.y); if (sp.rest.x !== p.x || sp.rest.y !== p.y) { if (sp.rest.x >= 0) sp.current = res.index; sp.rest = p; } }
                        onClicked: { sp.onlyCopy = false; sp.activate(res.index); }
                    }
                }
            }
        }
    }
    property point rest: Qt.point(-1, -1)
    function rowH(r: var): real { return r.pic ? 64 : r.chart ? 92 : r.long ? 56 : 40; }
    function headH(r: var, i: int): real { return r.section === undefined ? 0 : i === 0 ? 22 : 28; }

    // ── the round buttons ──
    Variants {
        model: sp.modes
        PanelWindow {
            id: mb
            required property var modelData
            readonly property int n: sp.modes.findIndex(m => m.id === modelData.id)
            readonly property bool on: sp.mode === modelData.id
            screen: Shell.screen
            visible: sp.open
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "macos-glass-spotmode:pill:clear"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; left: true }
            margins { top: sp.top; left: fieldWin.margins.left + sp.fieldW + 8 + n * (sp.fieldH + 8) }
            implicitWidth: sp.fieldH; implicitHeight: sp.fieldH
            color: "transparent"
            Glass {
                anchors.fill: parent
                radius: height / 2
                tint: mb.on ? Theme.accent : bm.containsMouse ? Theme.fill : Theme.glassThick
                Sym { anchors.centerIn: parent; text: mb.modelData.icon; size: 24; fill: mb.on ? 1 : 0; color: mb.on ? Theme.accentInk : Theme.text; scale: bm.pressed ? 0.88 : 1; Behavior on scale { NumberAnimation { duration: 90 } } }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Shell.spotMode = mb.on ? "" : mb.modelData.id }
            }
        }
    }
}
