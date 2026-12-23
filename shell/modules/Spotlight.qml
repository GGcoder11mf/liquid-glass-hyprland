import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Spotlight: a glass search capsule and, below it, a separate glass results panel.
// Apps · Calculator (qalc) · System actions · Files (fd, ~) · Web search. ↑↓ select, ↩ open, ⎋ close.
Scope {
    id: sp
    readonly property bool open: Shell.overlay === "spotlight"
    property string query: ""
    property int current: 0
    property string calc: ""
    property bool ratesAsked: false
    property var files: []
    readonly property real fieldW: 680
    readonly property real fieldH: 56
    readonly property real top: Math.round((Shell.screen?.height ?? 1080) * 0.22)

    onOpenChanged: {
        query = ""; calc = ""; files = []; current = 0;
        if (open) field.text = "";
    }

    readonly property var actions: [
        { text: "Lock Screen", icon: "lock", run: () => Quickshell.execDetached(["loginctl", "lock-session"]) },
        { text: "Sleep", icon: "bedtime", run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { text: "Restart…", icon: "restart_alt", run: () => Shell.confirm("restart") },
        { text: "Shut Down…", icon: "power_settings_new", run: () => Shell.confirm("shutdown") },
        { text: "Log Out…", icon: "logout", run: () => Shell.confirm("logout") },
        { text: "System Settings", icon: "settings", run: () => Shell.openSettings("") },
        { text: "Toggle Dark Mode", icon: "contrast", run: () => Prefs.dark = !Prefs.dark },
        { text: "Toggle Night Shift", icon: "wb_twilight", run: () => Shell.setNightShift(!Prefs.nightShift) },
        { text: "Toggle Tiling Mode", icon: "grid_view", run: () => Shell.setTiling(!Prefs.tiling) },
        { text: "Toggle Do Not Disturb", icon: "dark_mode", run: () => Prefs.dnd = !Prefs.dnd },
        { text: "Mission Control", icon: "view_quilt", run: () => Shell.toggleOverlay("mission") },
        { text: "Launchpad", icon: "apps", run: () => Shell.toggleOverlay("launchpad") },
        { text: "Empty Trash…", icon: "delete", run: () => Shell.confirm("trash") },
        { text: "Take Screenshot", icon: "screenshot_region", run: () => Shell.script("screenshot.sh", ["edit"]) },
        { text: "Pick Colour", icon: "colorize", run: () => Shell.run("sleep 0.3; hyprpicker -a -f hex") },
        { text: "Keyboard Shortcuts", icon: "keyboard", run: () => Shell.openSettings("keyboard") }
    ]

    // flat result list: { section?, title, sub, icon (theme) | sym (symbol), run }
    readonly property var results: {
        const q = query.trim();
        if (!q) return [];
        const out = [];
        const tm = q.trim().match(/^timer\s+(\d+(?:\.\d+)?)\s*(s|sec|seconds?|m|min|minutes?|h|hours?)?\s*(.*)$/i);
        if (tm) { const u = (tm[2] ?? "m")[0].toLowerCase(), sec = Number(tm[1]) * (u === "s" ? 1 : u === "h" ? 3600 : 60); out.push({ section: "Timer", title: "Start a " + tm[1] + (u === "s" ? " second" : u === "h" ? " hour" : " minute") + " timer", sub: tm[3] || "Shown in the Dynamic Island", sym: "timer", run: () => Shell.startTimer(sec, tm[3] ?? "") }); }
        if (calc !== "" && Prefs.spotCalc) out.push({ section: "Calculator", title: calc, sub: q + " =", sym: "calculate", run: () => Quickshell.execDetached(["wl-copy", calc]) });
        const apps = Apps.search(q, 6);
        apps.forEach((e, i) => out.push({ section: i === 0 ? "Applications" : undefined, title: Apps.label(e), sub: Apps.label(e) !== e.name ? e.name : e.genericName || e.comment || "", icon: Apps.icon(e.id), run: () => Apps.launch(e) }));
        const ql = q.toLowerCase();
        const acts = !Prefs.spotSystem ? [] : actions.filter(a => a.text.toLowerCase().includes(ql) || a.text.toLowerCase().split(/\s+/).some(w => w.startsWith(ql))).slice(0, 4);
        acts.forEach((a, i) => out.push({ section: i === 0 ? "System" : undefined, title: a.text, sub: "", sym: a.icon, run: a.run }));
        (Prefs.spotFiles ? files : []).forEach((f, i) => out.push({ section: i === 0 ? "Files" : undefined, title: f.replace(/\/$/, "").split("/").pop(), sub: f.replace(Quickshell.env("HOME"), "~"), sym: f.endsWith("/") ? "folder" : "description", run: () => Menus.open(f) }));
        const engines = { duckduckgo: "https://duckduckgo.com/?q=", google: "https://www.google.com/search?q=", bing: "https://www.bing.com/search?q=",
            brave: "https://search.brave.com/search?q=", startpage: "https://www.startpage.com/do/search?q=" };
        const engine = engines[Prefs.searchEngine] ?? engines.duckduckgo;
        if (Prefs.spotWeb) out.push({ section: "Web", title: "Search the web for “" + q + "”", sub: "", sym: "travel_explore", run: () => Quickshell.execDetached(["xdg-open", engine + encodeURIComponent(q)]) });
        return out;
    }
    onResultsChanged: current = Math.min(current, Math.max(0, results.length - 1))

    function activate(i) {
        const r = results[i];
        if (!r) return;
        Shell.closeAll();
        r.run();
    }

    IpcHandler {
        target: "spotlight"
        function search(q: string): void { if (!sp.open) Shell.toggleOverlay("spotlight"); field.text = q; }
    }

    // ── calculator + files (debounced) ──
    Timer {
        id: debounce
        interval: 120
        onTriggered: {
            const q = sp.query.trim();
            if (/^[=]|^[\d\s.,+\-*/^%()]+$|\b(sqrt|sin|cos|tan|log|pi|to|in)\b|\d\s*[a-z]+\s+(to|in)\s/i.test(q) && /\d|pi/.test(q)) {
                if (!sp.ratesAsked) { sp.ratesAsked = true; Quickshell.execDetached(["qalc", "-t", "-e", "1"]); }     // currency rates refresh in the background
                calcProc.command = ["qalc", "-t", q.replace(/^=/, "").replace(/\b(to|in)\s+(?!(hex|bin|oct|dec|base|roman|fraction|mixed|utc|time|bases|calendars|factors)\b)(?=[^\s\d-])/i, "to -")];
                calcProc.running = false; calcProc.running = true;
            } else sp.calc = "";
            if (q.length >= 2) {
                fileProc.command = ["fd", "--max-results", "5", "--max-depth", "5", "-i", "--exclude", ".*", "--", q, Quickshell.env("HOME")];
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
        anchors.top: true
        margins.top: sp.top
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
                text: "search"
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
                    text: "Spotlight Search"
                    font.family: Theme.display
                    font.pixelSize: 22
                    color: Theme.text3
                }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) Shell.closeAll();
                    else if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) sp.current = Math.min(sp.results.length - 1, sp.current + 1);
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) sp.current = Math.max(0, sp.current - 1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) sp.activate(sp.current);
                    else return;
                    e.accepted = true;
                }
            }
        }
    }

    // ── results ──
    PanelWindow {
        screen: Shell.screen
        visible: sp.open && sp.results.length > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-spotres:r" + Theme.radiusPanel + ":panel"
        exclusionMode: ExclusionMode.Ignore
        anchors.top: true
        margins.top: sp.top + sp.fieldH + 8
        implicitWidth: sp.fieldW
        implicitHeight: list.height + 16
        color: "transparent"

        Glass {
            anchors.fill: parent
            radius: Theme.radiusPanel
            tint: Theme.glassThick
            Column {
                id: list
                x: 8; y: 8
                width: parent.width - 16
                Repeater {
                    model: sp.results
                    Column {
                        id: res
                        required property var modelData
                        required property int index
                        width: list.width
                        Txt {
                            visible: res.modelData.section !== undefined
                            leftPadding: 12
                            topPadding: res.index === 0 ? 2 : 8
                            bottomPadding: 4
                            text: res.modelData.section ?? ""
                            font.pixelSize: Theme.textSm
                            font.weight: Font.DemiBold
                            color: Theme.text2
                        }
                        Rectangle {
                            id: row
                            readonly property bool sel: sp.current === res.index
                            width: parent.width
                            height: 40
                            radius: 10
                            color: sel ? Theme.accent : "transparent"
                            Item {
                                id: ic
                                x: 10
                                width: 28; height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                IconImage {
                                    anchors.fill: parent
                                    visible: !!res.modelData.icon
                                    source: res.modelData.icon ?? ""
                                    mipmap: true
                                }
                                Sym {
                                    anchors.centerIn: parent
                                    visible: !res.modelData.icon
                                    text: res.modelData.sym ?? ""
                                    size: 22
                                    color: row.sel ? Theme.accentInk : Theme.text
                                }
                            }
                            Txt {
                                id: t
                                anchors.left: ic.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, parent.width * 0.6)
                                text: res.modelData.title
                                font.pixelSize: Theme.textLg - 1
                                font.weight: Font.Medium
                                color: row.sel ? Theme.accentInk : Theme.text
                            }
                            Txt {
                                anchors.left: t.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: res.modelData.sub ? "— " + res.modelData.sub : ""
                                color: row.sel ? Qt.alpha(Theme.accentInk, 0.75) : Theme.text2
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: sp.current = res.index
                                onClicked: sp.activate(res.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
