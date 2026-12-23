import QtQuick
import Kit
Frame {
    id: w
    width: 960; height: 680; minimumWidth: 720; minimumHeight: 460
    title: "Activity Monitor"
    property string tab: Os.setting("tab", "cpu")
    onTabChanged: { Os.setSetting("tab", tab); if (tab === "mem") { sm.sortKey = "mem"; sm.sortDesc = true; } else if (tab === "disk") { sm.sortKey = "disk"; sm.sortDesc = true; } else if (tab === "cpu" || tab === "net") { sm.sortKey = "cpu"; sm.sortDesc = true; } }
    property int sel: -1
    readonly property var d: sm.now
    readonly property var h: sm.history
    SysMon { id: sm; active: w.visible && w.visibility !== Window.Minimized; gpu: w.tab === "gpu"; filter: q.text; scope: Os.setting("scope", "mine"); interval: Os.setting("interval", 2000) }
    function pct(v) { return (v ?? 0).toFixed((v ?? 0) < 10 ? 1 : 0) + "%"; }
    function rate(v) { return Os.bytes(v ?? 0) + "/s"; }
    function long(s) { const m = Math.floor(s / 60), hh = Math.floor(m / 60), dd = Math.floor(hh / 24); return dd ? `${dd} d ${hh % 24} h` : hh ? `${hh} h ${m % 60} min` : `${m} min`; }
    function cputime(s) { const m = Math.floor(s / 60); return m >= 60 ? `${Math.floor(m / 60)}:${String(m % 60).padStart(2, "0")}:${String(Math.floor(s % 60)).padStart(2, "0")}` : `${m}:${(s % 60).toFixed(2).padStart(5, "0")}`; }
    function quit(pid, force) {
        const p = sm.detail(pid); if (!p.pid) return;
        const go = f => { const r = sm.kill(pid, f); if (r) Qt.callLater(() => ask.show({ title: `“${p.name}” is still running`, text: r, buttons: [{ text: "OK", primary: true, cancel: true }] })); };
        ask.show({ title: `Quit “${p.name}”?`, text: "Quit asks it to close and lets it tidy up. Force Quit ends it at once, and unsaved work in it is lost.", buttons: [{ text: "Cancel", cancel: true }, { text: "Force Quit", danger: true, action: () => go(true) }, { text: "Quit", primary: true, action: () => go(false) }] });
    }
    Shortcut { sequence: "Ctrl+F"; onActivated: q.input.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+1"; onActivated: w.tab = "cpu" }
    Shortcut { sequence: "Ctrl+2"; onActivated: w.tab = "mem" }
    Shortcut { sequence: "Ctrl+3"; onActivated: w.tab = "disk" }
    Shortcut { sequence: "Ctrl+4"; onActivated: w.tab = "net" }
    Shortcut { sequence: "Ctrl+5"; enabled: !!sm.host.gpu; onActivated: w.tab = "gpu" }
    Shortcut { sequence: "Ctrl+I"; onActivated: if (w.sel > 0) det.show(w.sel) }
    Component.onCompleted: tl.forceActiveFocus()
    Rectangle { width: parent.width; height: w.barH; color: "transparent"; Rectangle { y: w.barH - 1; width: parent.width; height: 1; color: Theme.separator } }
    Row { x: 88; y: 10; spacing: 4; IconBtn { icon: "cancel"; tip: "Quit the selected process"; enabled: w.sel > 0; onClicked: w.quit(w.sel) } IconBtn { icon: "info"; tip: "Details"; enabled: w.sel > 0; onClicked: det.show(w.sel) } IconBtn { id: mo; icon: "more_horiz"; onClicked: w.menu.popupAt(mo, [{ header: "Show" }].concat([["mine", "My Processes"], ["apps", "Apps"], ["all", "All Processes"]].map(x => ({ text: x[1], checked: sm.scope === x[0], action: () => { sm.scope = x[0]; Os.setSetting("scope", x[0]); } }))).concat([{ sep: true }, { header: "Update" }]).concat([[1000, "Every second"], [2000, "Every 2 seconds"], [5000, "Every 5 seconds"]].map(x => ({ text: x[1], checked: sm.interval === x[0], action: () => { sm.interval = x[0]; Os.setSetting("interval", x[0]); } })))) } }
    Segmented { anchors.horizontalCenter: parent.horizontalCenter; y: 10; options: [{ value: "cpu", label: "CPU" }, { value: "mem", label: "Memory" }, { value: "disk", label: "Disk" }, { value: "net", label: "Network" }].concat(sm.host.gpu ? [{ value: "gpu", label: "Graphics" }] : []); value: w.tab; onPicked: v => w.tab = v }
    Field { id: q; anchors.right: parent.right; anchors.rightMargin: 12; y: 10; width: Math.min(200, w.width / 5); icon: "search"; placeholder: "Search"; clearable: true; onEscaped: tl.forceActiveFocus() }

    component Card: Rectangle { property string t; property string v: ""; default property alias c: inn.data; radius: 14; color: Theme.fill; Txt { x: 14; y: 9; text: parent.t; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.text2 } Txt { anchors.right: parent.right; anchors.rightMargin: 14; y: 7; text: parent.v; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) } Item { id: inn; x: 14; y: 32; width: parent.width - 28; height: parent.height - 44 } }
    component Stat: Item { property string k; property string v; property color dot: "transparent"; width: parent ? parent.width : 100; height: 21; Rectangle { visible: parent.dot.a > 0; y: 7; width: 8; height: 8; radius: 4; color: parent.dot } Txt { x: parent.dot.a > 0 ? 15 : 0; height: 21; text: parent.k; font.pixelSize: 12; color: Theme.text2 } Txt { anchors.right: parent.right; height: 21; text: parent.v; font.pixelSize: 12; font.features: ({ "tnum": 1 }) } }
    Item {
        id: top_
        x: 14; y: w.barH + 12; width: parent.width - 28; height: w.tab === "gpu" ? parent.height - y - 14 : 176
        readonly property real half: (width - 12) * 0.62
        // CPU
        Row { visible: w.tab === "cpu"; spacing: 12; anchors.fill: parent
            Card { width: top_.half; height: 176; t: "PROCESSOR"; v: w.pct(w.d.cpu); Graph { anchors.fill: parent; max: 100; values: w.h.cpu ?? []; values2: w.h.sys ?? []; color: Theme.accent; color2: Theme.red } }
            Card { width: top_.width - top_.half - 12; height: 176; t: "THREADS"; v: w.d.temp ? Math.round(w.d.temp) + " °C" : ""
                Row { id: bars; width: parent.width; height: 52; spacing: 3; Repeater { model: sm.host.threads; Rectangle { required property int index; width: (bars.width - (sm.host.threads - 1) * 3) / sm.host.threads; height: 52; radius: 3; color: Theme.fill; Rectangle { anchors.bottom: parent.bottom; width: parent.width; radius: 3; height: Math.max(2, 52 * (w.d.cores?.[parent.index] ?? 0) / 100); color: Theme.accent; Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } } } } } }
                Column { y: 58; width: parent.width; Stat { k: "System"; v: w.pct(w.d.sys); dot: Theme.red } Stat { k: "Load (1, 5, 15 min)"; v: w.d.load ?? "" } Stat { k: "Processes, threads"; v: `${w.d.procs ?? 0}, ${w.d.threads ?? 0}` } Stat { k: "Running for"; v: w.long(w.d.uptime ?? 0) } } } }
        Row { visible: w.tab === "mem"; spacing: 12; anchors.fill: parent
            Card { width: top_.half; height: 176; t: "MEMORY IN USE"; v: w.pct(100 * (w.d.mem ?? 0) / (w.d.memTotal || 1)); Graph { anchors.fill: parent; max: 100; values: w.h.mem ?? []; color: Theme.green } }
            Card { width: top_.width - top_.half - 12; height: 176; t: "DETAILS"; Column { width: parent.width; Stat { k: "Installed"; v: Os.bytes(w.d.memTotal ?? 0) } Stat { k: "In use"; v: Os.bytes(w.d.mem ?? 0); dot: Theme.green } Stat { k: "Cached files"; v: Os.bytes(w.d.cached ?? 0) } Stat { k: "Empty"; v: Os.bytes(w.d.free ?? 0) } Stat { k: "Swap used"; v: `${Os.bytes(w.d.swap ?? 0)} of ${Os.bytes(w.d.swapTotal ?? 0)}` } } } }
        Row { visible: w.tab === "disk"; spacing: 12; anchors.fill: parent
            Card { width: top_.half; height: 176; t: "READING AND WRITING"; Graph { anchors.fill: parent; values: w.h.dr ?? []; values2: w.h.dw ?? []; color: Theme.accent; color2: Theme.orange } Row { y: -24; anchors.right: parent.right; spacing: 14; Txt { text: "Read " + w.rate(w.d.dr); font.pixelSize: 12; color: Theme.accent } Txt { text: "Write " + w.rate(w.d.dw); font.pixelSize: 12; color: Theme.orange } } }
            Card { width: top_.width - top_.half - 12; height: 176; t: "VOLUMES"; clip: true; ListView { anchors.fill: parent; clip: true; spacing: 8; model: w.d.volumes ?? []; interactive: contentHeight > height; delegate: Item { required property var modelData; width: ListView.view.width; height: 34; Txt { text: parent.modelData.name; font.pixelSize: 12; width: parent.width / 2 } Txt { anchors.right: parent.right; text: Os.bytes(parent.modelData.free) + " free"; font.pixelSize: 11; color: Theme.text2 } Rectangle { y: 20; width: parent.width; height: 7; radius: 4; color: Theme.fillPress; Rectangle { readonly property real f: 1 - modelData.free / Math.max(1, modelData.total); width: parent.width * f; height: 7; radius: 4; color: f > 0.9 ? Theme.red : Theme.accent } } } } } }
        Row { visible: w.tab === "net"; spacing: 12; anchors.fill: parent
            Card { width: top_.half; height: 176; t: "TRAFFIC"; Graph { anchors.fill: parent; values: w.h.rx ?? []; values2: w.h.tx ?? []; color: Theme.accent; color2: Theme.red } Row { y: -24; anchors.right: parent.right; spacing: 14; Txt { text: "↓ " + w.rate(w.d.rx); font.pixelSize: 12; color: Theme.accent } Txt { text: "↑ " + w.rate(w.d.tx); font.pixelSize: 12; color: Theme.red } } }
            Card { width: top_.width - top_.half - 12; height: 176; t: "SINCE START-UP"; Column { width: parent.width; Stat { k: "Downloaded"; v: Os.bytes(w.d.rxAll ?? 0); dot: Theme.accent } Stat { k: "Uploaded"; v: Os.bytes(w.d.txAll ?? 0); dot: Theme.red } Txt { width: parent.width; topPadding: 8; wrapMode: Text.Wrap; font.pixelSize: 11; color: Theme.text3; text: "Linux only tells administrators how much each app uses, so the list below shows the processor." } } } }
        Column { visible: w.tab === "gpu"; spacing: 12; anchors.fill: parent
            Row { spacing: 12
                Card { width: (top_.width - 12) / 2; height: 210; t: "GRAPHICS PROCESSOR"; v: w.pct(w.d.gpu); Graph { anchors.fill: parent; max: 100; values: w.h.gpu ?? []; color: "#bf5af2" } }
                Card { width: (top_.width - 12) / 2; height: 210; t: "GRAPHICS MEMORY"; v: Os.bytes(w.d.gpuMem ?? 0); Graph { anchors.fill: parent; max: 100; values: w.h.gpuMem ?? []; color: Theme.green } } }
            Card { width: top_.width; height: 160; t: "DETAILS"; Column { width: parent.width; Stat { k: "Card"; v: w.d.gpuName ?? "Reading…" } Stat { k: "Memory"; v: `${Os.bytes(w.d.gpuMem ?? 0)} of ${Os.bytes(w.d.gpuTotal ?? 0)}` } Stat { k: "Temperature"; v: w.d.gpuTemp ? w.d.gpuTemp + " °C" : "—" } Stat { k: "Power"; v: w.d.gpuPower ? w.d.gpuPower.toFixed(0) + " W" : "—" } Stat { k: "Fan"; v: w.d.gpuFan !== undefined ? w.d.gpuFan + "%" : "—" } } }
            Card { width: top_.width; height: 126; t: "THIS COMPUTER"; Column { width: parent.width; Stat { k: "Processor"; v: sm.host.cpu } Stat { k: "Cores, threads"; v: `${sm.host.cores}, ${sm.host.threads}` } Stat { k: "System"; v: `${sm.host.os}, Linux ${sm.host.kernel}` } } } }
    }
    // process table
    readonly property var cols: [{ k: "name", t: "Name", w: 0 }, { k: "cpu", t: "% CPU", w: 74 }, { k: "mem", t: "Memory", w: 90 }, { k: "disk", t: "Disk", w: 90 }, { k: "threads", t: "Threads", w: 72 }, { k: "time", t: "CPU Time", w: 90 }, { k: "pid", t: "PID", w: 72 }, { k: "user", t: "User", w: 80 }]
    readonly property real nameW: width - 28 - cols.reduce((a, c) => a + c.w, 0)
    Item {
        visible: w.tab !== "gpu"; x: 14; y: top_.y + 188; width: parent.width - 28; height: parent.height - y
        Row { Repeater { model: w.cols; Hover { id: hc; required property var modelData; required property int index; width: modelData.w || w.nameW; height: 26; radius: 6; Txt { x: 8; width: parent.width - 16; height: 26; horizontalAlignment: hc.index ? Text.AlignRight : Text.AlignLeft; text: (sm.sortKey === hc.modelData.k ? (sm.sortDesc ? "▾ " : "▴ ") : "") + hc.modelData.t; font.pixelSize: 11; font.weight: sm.sortKey === hc.modelData.k ? Font.Bold : Font.Medium; color: Theme.text2 } onClicked: { if (sm.sortKey === modelData.k) sm.sortDesc = !sm.sortDesc; else { sm.sortKey = modelData.k; sm.sortDesc = !["name", "user", "pid"].includes(modelData.k); } } } } }
        Rectangle { y: 27; width: parent.width; height: 1; color: Theme.separator }
        ListView {
            id: tl
            y: 29; width: parent.width; height: parent.height - y; clip: true; model: sm; boundsBehavior: Flickable.StopAtBounds; reuseItems: true; bottomMargin: 8
            function mv(d) { const i = Math.max(0, Math.min(count - 1, sm.indexOf(w.sel) + d)); w.sel = sm.data(sm.index(i, 0), 257); positionViewAtIndex(i, ListView.Contain); }
            Keys.onUpPressed: mv(-1); Keys.onDownPressed: mv(1); Keys.onDeletePressed: if (w.sel > 0) w.quit(w.sel); Keys.onReturnPressed: if (w.sel > 0) det.show(w.sel)
            delegate: Rectangle {
                id: r
                required property int index
                required property int pid
                required property string name
                required property real cpu
                required property real mem
                required property int threads
                required property string user
                required property real disk
                required property real time
                required property string icon
                readonly property bool on: pid === w.sel
                readonly property color ink: on ? Theme.accentInk : Theme.text
                width: tl.width; height: 25; radius: 6; color: on ? Theme.accent : index % 2 ? Theme.stripe : "transparent"
                Image { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: r.icon ? "image://icon/" + r.icon : ""; sourceSize: Qt.size(32, 32); mipmap: true; id: ic; visible: r.icon !== "" && implicitWidth > 1 && status === Image.Ready }
                Sym { x: 8; anchors.verticalCenter: parent.verticalCenter; size: 15; text: "terminal"; color: r.on ? r.ink : Theme.text3; visible: !ic.visible }
                Txt { x: 32; width: w.nameW - 36; height: 25; text: r.name; color: r.ink }
                Repeater { model: [r.cpu.toFixed(1), Os.bytes(r.mem), r.disk > 0 ? Os.bytes(r.disk) + "/s" : "–", r.threads, w.cputime(r.time), r.pid, r.user]; Txt { required property var modelData; required property int index; x: w.nameW + w.cols.slice(1, index + 1).reduce((a, c) => a + c.w, 0); width: w.cols[index + 1].w - 8; height: 25; horizontalAlignment: Text.AlignRight; text: modelData; font.pixelSize: 12; font.features: ({ "tnum": 1 }); color: r.on ? r.ink : index === 6 ? Theme.text2 : Theme.text } }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { w.sel = r.pid; tl.forceActiveFocus(); const p = r.pid; if (m.button === Qt.RightButton) w.menu.popup([{ text: "Details", icon: "info", action: () => det.show(p) }, { text: "Copy Name", icon: "content_copy", action: () => Os.copyText(sm.detail(p).name) }, { text: "Show Program in Files", icon: "folder", enabled: !!sm.detail(p).exe, action: () => Sys.reveal(sm.detail(p).exe) }, { sep: true }, { text: "Quit…", icon: "cancel", danger: true, action: () => w.quit(p) }]); } onDoubleClicked: det.show(r.pid) }
            }
        }
        ScrollBar { flick: tl; anchors.topMargin: 2 }
    }
    Sheet {
        id: det
        w: 460; property var p: ({}); title: p.name ?? ""
        function show(pid) { p = sm.detail(pid); if (p.pid) open = true; }
        Repeater { model: det.open ? [["PID", det.p.pid], ["Parent", `${det.p.parent || "—"} (${det.p.ppid})`], ["User", det.p.user], ["Started", Qt.formatDateTime(det.p.started, "d MMM, hh:mm:ss")], ["CPU, memory", `${(det.p.cpu ?? 0).toFixed(1)}%, ${Os.bytes(det.p.mem ?? 0)}`], ["Program", det.p.exe || "Not visible to you"], ["Folder", det.p.cwd || "Not visible to you"], ["Command", det.p.cmd || "—"]] : []; Row { required property var modelData; spacing: 10; Txt { width: 90; horizontalAlignment: Text.AlignRight; text: parent.modelData[0]; color: Theme.text2; font.pixelSize: 12 } Txt { width: 320; text: parent.modelData[1]; wrapMode: Text.WrapAnywhere; maximumLineCount: 4 } } }
        Item { width: parent.width; height: 34; Btn { y: 6; text: "Quit…"; danger: true; onClicked: { const x = det.p.pid; det.open = false; w.quit(x); } } Btn { y: 6; anchors.right: parent.right; text: "Done"; primary: true; onClicked: det.close() } }
    }
}
