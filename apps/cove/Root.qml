import QtQuick
import Kit
// Application root: keeps track of windows and answers "rice-cove …" from the outside
QtObject {
    id: root
    property var windows: []
    readonly property Component browser: Component { Browser {} }
    // shared, remembered settings
    property QtObject cfg: QtObject {
        id: c
        property string view: Os.setting("view", "icons")
        property int iconSize: Os.setting("iconSize", 72)
        property string sort: Os.setting("sort", "name")
        property bool desc: Os.setting("desc", false)
        property bool foldersFirst: Os.setting("foldersFirst", true)
        property bool hidden: Os.setting("hidden", false)
        property bool sidebar: Os.setting("sidebar", true)
        property bool pathBar: Os.setting("pathBar", true)
        property bool single: Os.setting("single", false)
        property bool previews: Os.setting("previews", true)
        property bool extensions: Os.setting("extensions", true)
        property string startAt: Os.setting("startAt", Os.home)
        property var smart: Os.setting("smart", [])              // smart folders: [{ id, name, path: "search:…" }]
        property var favourites: Os.setting("favourites", [])
        property var dirViews: Os.setting("dirViews", {})
        property var columns: Os.setting("columns", ["modified", "size", "kind"])
        property bool confirmTrash: Os.setting("confirmTrash", false)
        function put(k, v) { c[k] = v; Os.setSetting(k, v); }
    }
    // file dialogs of other apps
    readonly property Component pickerC: Component { Picker {} }
    readonly property Connections portal: Connections {
        target: FilePortal
        function onRequest(r) { const w = pickerC.createObject(null, { app: root, req: r }); FilePortal.attach(w, r.parent); w.visible = true; w.requestActivate(); }
    }
    function open(path, select) {
        const w = browser.createObject(null, { app: root, start: path || cfg.startAt, select: select ?? [] });
        windows = windows.concat([w]);
        w.closing.connect(() => { windows = windows.filter(x => x !== w); w.destroy(200); });
        w.visible = true; w.requestActivate();
        return w;
    }
    readonly property Connections listener: Connections {
        target: Os
        function onCommand(args, cwd) {
            if (args.includes("--quit")) return Qt.quit();
            const paths = args.filter(a => !a.startsWith("--")).map(a => Fs.expand(a, cwd));
            if (args.includes("--daemon") && !paths.length) return;
            if (args.includes("--search")) { const w = root.open(cwd); w.pane.search(args[args.indexOf("--search") + 1] ?? ""); return; }
            if (args.includes("--info")) { const w = root.open(paths[0].replace(/\/[^/]*$/, "") || "/", [paths[0]]); w.info(paths); return; }
            if (args.includes("--select")) { const by = {}; for (const p of paths) { const d = p.replace(/\/[^/]*$/, "") || "/"; (by[d] = by[d] ?? []).push(p); } for (const d in by) root.open(d, by[d]); return; }
            if (!paths.length) return void root.open("");
            for (const p of paths) p.includes(":") && !p.startsWith("/") || Fs.isDir(p) ? root.open(p) : root.open(p.replace(/\/[^/]*$/, "") || "/", [p]);
        }
    }
}
