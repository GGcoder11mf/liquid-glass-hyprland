import QtQuick
import QtWebEngine
import Kit
QtObject {
    id: root
    property var windows: []
    property var downs: []
    property var closedTabs: []
    property int cut: Os.setting("cut", 0)
    readonly property var engines: [["Google", "https://www.google.com/search?q=%s"], ["DuckDuckGo", "https://duckduckgo.com/?q=%s"], ["Brave", "https://search.brave.com/search?q=%s"], ["Bing", "https://www.bing.com/search?q=%s"]]
    function engineName() { return engines.find(e => e[1] === cfg.engine)?.[0] ?? "the web"; }
    readonly property Component winC: Component { Win {} }
    property QtObject cfg: QtObject {
        id: c
        property string engine: Os.setting("engine", "https://www.google.com/search?q=%s")
        property bool suggest: Os.setting("suggest", true)
        property bool restore: Os.setting("restore", true)
        property bool vertical: Os.setting("vertical", false)
        property bool marksBar: Os.setting("marksBar", false)
        property bool fullUrl: Os.setting("fullUrl", false)
        property bool forceDark: Os.setting("forceDark", false)
        property bool autoplay: Os.setting("autoplay", false)
        property bool askSave: Os.setting("askSave", false)
        property bool js: true
        property bool savePasswords: Os.setting("savePasswords", true)
        property bool readerSerif: Os.setting("readerSerif", true)
        property int readerSize: Os.setting("readerSize", 18)
        property real zoom: Os.setting("zoom", 1)
        property bool autoGroup: Os.setting("autoGroup", true)
        property var topics: Os.setting("topics", {})              // host → topic, learned from titles
        property var zooms: Os.setting("zooms", {})
        function put(k, v) { c[k] = v; if (k !== "js") Os.setSetting(k, v); }
    }
    function open(urls, secret) {
        const w = winC.createObject(null, { app: root, secret: !!secret });
        const old = !secret && !windows.length && cfg.restore ? Os.setting("session", []) : [];
        windows = windows.concat([w]);
        w.closing.connect(() => { const last = windows.filter(x => !x.secret).length <= 1; if (!secret && last) w.saveNow(); windows = windows.filter(x => x !== w); w.gone = true; w.destroy(300); if (!windows.length) quit.start(); });
        if (old.length) { w.groupNames = Os.setting("groupNames", {}); w.folded = Os.setting("groupsFolded", {}); }
        for (const t of old) w.add(t.url, { lazy: true, title: t.title, icon: t.icon, pinned: t.pinned, group: t.group, bg: true });
        for (const u of urls) w.add(u, {});
        if (!urls.length) { const i = old.findIndex(t => t.on); if (old.length) w.show(w.model.get(Math.max(0, i)).key); else w.add("", {}); }
        w.visible = true; w.requestActivate();
        return w;
    }
    readonly property Timer quit: Timer { interval: 400; onTriggered: if (!root.windows.length && !root.downs.some(d => d.live)) Qt.quit(); else if (!root.windows.length) start() }
    readonly property Timer keepCut: Timer { interval: 3000; onTriggered: Os.setSetting("cut", root.cut) }
    readonly property Binding scheme: Binding { target: root; property: "dark"; value: Theme.dark }
    property bool dark: true
    onDarkChanged: Rip.setDark(dark)
    Component.onCompleted: Rip.setDark(Theme.dark)
    readonly property Component dl: Component {
        QtObject {
            id: d
            property var req
            property string name: req?.downloadFileName ?? ""
            property string path: (req?.downloadDirectory ?? "") + "/" + name
            property string from: String(req?.url ?? "")
            property bool live: true
            property var then: null
            property bool done: false
            property bool failed: false
            property bool paused: false
            property real part: 0
            property string note: "Starting…"
            property real at: Date.now()
            property real seen: 0
            property real speed: 0
            property real told: 0                 // the desktop shows bigger downloads in its island
            readonly property bool hush: String(req?.view?.profile?.offTheRecord ?? false) === "true"
            function tell(v, t) { if (hush) return; const n = Date.now(); if (v < 1 && n - told < 1000) return; if (v >= 1 && !told) return; told = n; Os.shell(["shell", "progress", id0, "download", name, String(v), t]); }
            property string id0: ""
            Component.onCompleted: id0 = "ripple" + Date.now()
            function toggle() { paused ? req.resume() : req.pause(); paused = !paused; if (paused) note = "Paused"; }
            function stop() { req.cancel(); }
            readonly property Connections cn: Connections {
                target: d.req ?? null
                function onReceivedBytesChanged() {
                    const now = Date.now(), r = d.req.receivedBytes, tot = d.req.totalBytes;
                    d.part = tot > 0 ? r / tot : 0;
                    if (now - d.at < 500) return;
                    const v = (r - d.seen) / (now - d.at) * 1000; d.speed = d.speed ? d.speed * 0.7 + v * 0.3 : v; d.at = now; d.seen = r;
                    const s = tot > 0 && d.speed > 0 ? Math.round((tot - r) / d.speed) : 0;
                    d.note = Os.bytes(r) + (tot > 0 ? " of " + Os.bytes(tot) : "") + " · " + Os.bytes(d.speed) + "/s" + (s ? " · " + (s > 90 ? Math.round(s / 60) + " min" : s + " s") + " left" : "");
                    if (tot > 8e6 || tot <= 0) d.tell(tot > 0 ? Math.min(0.999, d.part) : -1, d.note);
                }
                function onIsFinishedChanged() {
                    if (!d.req || !d.req.isFinished) return;
                    const st = d.req.state; d.live = false; d.done = st === WebEngineDownloadRequest.DownloadCompleted; d.failed = !d.done; d.part = 1;
                    d.note = d.done ? Os.bytes(d.req.totalBytes > 0 ? d.req.totalBytes : d.req.receivedBytes) : st === WebEngineDownloadRequest.DownloadCancelled ? "Cancelled" : "Failed: " + d.req.interruptReasonString;
                    if (d.told) { if (d.done) d.tell(1, ""); else Os.shell(["shell", "endprogress", d.id0]); }
                    if (d.done && !root.windows.some(w => w.active)) Os.notify("Download finished", d.name, "rice.ripple");
                    if (d.then && d.done) d.then(d.path);
                    root.downs = root.downs.slice(); d.req = null;
                }
            }
        }
    }
    property var wallNext: null                    // the next download is a picture for the desktop
    function download(r) {
        if (wallNext) {
            const f = wallNext; wallNext = null; wallWait.stop();
            r.downloadDirectory = Rip.wallpapers(); r.downloadFileName = Rip.uniqueDownload(r.downloadDirectory, r.downloadFileName);
            take(r, true); downs[0].then = f; return;
        }
        r.downloadFileName = Rip.uniqueDownload(r.downloadDirectory, r.downloadFileName);
        const w = windows.find(x => x.active) ?? windows[0];
        if (cfg.askSave && w) { w.askSave(r); return; }
        take(r);
    }
    readonly property Timer wallWait: Timer { interval: 8000; onTriggered: root.wallNext = null }
    function take(r, quiet) { downs = [dl.createObject(root, { req: r, name: r.downloadFileName, path: r.downloadDirectory + "/" + r.downloadFileName, from: String(r.url) })].concat(downs).slice(0, 60); r.accept(); if (!quiet) (windows.find(x => x.active) ?? windows[0])?.toast("Downloading “" + r.downloadFileName + "”"); }
    readonly property Connections d1: Connections { target: Rip.profile; function onDownloadRequested(r) { root.download(r); } }
    property Connections d2: null
    readonly property Component d2c: Component { Connections { target: Rip.secret; function onDownloadRequested(r) { root.download(r); } } }
    readonly property Connections counts: Connections { target: Rip; function onBlocked() { root.cut++; if (!root.keepCut.running) root.keepCut.start(); } function onSay(m) { (root.windows.find(x => x.active) ?? root.windows[0])?.toast(m); } }
    readonly property Connections listener: Connections {
        target: Os
        function onCommand(args, cwd) {
            const ext = args.indexOf("--add-extension");
            if (ext >= 0) { const f = args[ext + 1] ?? ""; Rip.addExtension(f.startsWith("/") ? f : cwd + "/" + f); args = args.filter((a, i) => i !== ext && i !== ext + 1); if (root.windows.length && !args.length) return; }
            const urls = args.filter(a => !a.startsWith("--")).map(a => String(Rip.resolve(a.startsWith("/") || a.includes(":") || a.includes(".") && !a.match(/\.(html?|pdf|svg|png|jpe?g|txt)$/i) ? a : cwd + "/" + a, root.cfg.engine)));
            if (args.includes("--private")) { if (!root.d2) root.d2 = root.d2c.createObject(root); root.open(urls, true); return; }
            const w = root.windows.find(x => !x.secret);
            if (args.includes("--new-window") || !w) { const n = root.open(urls, false); return; }
            if (urls.length) for (const u of urls) w.add(u, {}); else w.add("", {});
            w.requestActivate();
        }
    }
}
