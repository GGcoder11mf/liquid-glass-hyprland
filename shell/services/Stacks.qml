pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import Qt.labs.folderlistmodel

// Folders in the Dock (Prefs.dockStacks: "path" or "path|fan" / "path|grid"), newest file first, and which apps
// still run without a window. modules/StackView.qml opens them.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    function full(p: string): string { return p.replace(/^~/, home); }
    function pathOf(s: string): string { return s.split("|")[0]; }
    function modeOf(s: string): string { return s.split("|")[1] ?? "auto"; }
    property var files: ({})                 // path → [{ name, path, url, dir, pic }]
    readonly property var list: Prefs.dockStacks.map(pathOf)
    property string open: ""                 // the folder that is open now
    property rect from                       // its place in the Dock, screen-local
    readonly property string mode: { const m = modeOf(Prefs.dockStacks.find(s => pathOf(s) === open) ?? ""), n = (files[open] ?? []).length; return m === "auto" ? (n > 9 ? "grid" : "fan") : m; }

    Instantiator {
        model: root.list
        FolderListModel {
            id: f
            required property string modelData
            folder: "file://" + root.full(modelData).split("/").map(encodeURIComponent).join("/")
            showDirs: true; showHidden: false; showOnlyReadable: true
            sortField: FolderListModel.Time
            readonly property int sum: count
            function read(): void {
                const l = [];
                for (let i = 0; i < Math.min(count, 60); i++) {
                    const n = get(i, "fileName"), d = get(i, "fileIsDir");
                    if (/\.(part|crdownload|download|tmp)$/i.test(n)) continue;
                    l.push({ name: n, path: get(i, "filePath"), url: String(get(i, "fileUrl")), dir: d, pic: !d && /\.(png|jpe?g|webp|gif|svg|bmp|avif)$/i.test(n) });
                }
                const o = Object.assign({}, root.files); o[modelData] = l; root.files = o;
            }
            onStatusChanged: if (status === FolderListModel.Ready) read()
            onRowsInserted: later.restart()
            onRowsRemoved: later.restart()
            onModelReset: later.restart()
            onDataChanged: later.restart()
            property Timer later: Timer { interval: 60; onTriggered: f.read() }
        }
    }
    readonly property var types: ({ pdf: "application-pdf", zip: "application-zip", gz: "application-zip", xz: "application-zip", zst: "application-zip", "7z": "application-zip", rar: "application-zip", mp3: "audio-x-generic", flac: "audio-x-generic", ogg: "audio-x-generic", wav: "audio-x-generic", m4a: "audio-x-generic", mp4: "video-x-generic", mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic", appimage: "application-x-executable", deb: "package-x-generic", iso: "application-x-cd-image", html: "text-html", doc: "x-office-document", docx: "x-office-document", odt: "x-office-document", xlsx: "x-office-spreadsheet", pptx: "x-office-presentation" })
    function icon(f: var): string { return Quickshell.iconPath(f.dir ? "folder" : types[f.name.split(".").pop().toLowerCase()] ?? "text-x-generic", "text-x-generic"); }
    function name(p: string): string { return full(p).replace(/\/+$/, "").split("/").pop() || "Computer"; }

    function toggle(p: string, r: rect): void { if (open === p) { open = ""; return; } Shell.closeAll(); from = r; open = p; }
    function add(p: string): void { const q = p.replace(/\/+$/, "").replace(new RegExp("^" + home + "(?=/|$)"), "~"); if (q && !list.includes(q)) Prefs.dockStacks = [...Prefs.dockStacks, q]; }
    function remove(p: string): void { if (open === p) open = ""; Prefs.dockStacks = Prefs.dockStacks.filter(s => pathOf(s) !== p); }
    function setMode(p: string, m: string): void { Prefs.dockStacks = Prefs.dockStacks.map(s => pathOf(s) === p ? p + "|" + m : s); }

    // ── dropped on the Dock ── files move into the folder (nothing is ever overwritten)
    function local(urls: var): var { return urls.map(String).filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7))); }
    function drop(it: var, urls: var): bool {
        const l = local(urls);
        if (!l.length) return false;
        if (it.kind === "stack") Quickshell.execDetached(["mv", "-n", "-t", full(it.id), "--", ...l]);
        else if (it.kind === "trash") Quickshell.execDetached(["gio", "trash", "--", ...l]);
        else if (it.kind === "app" && !["launchpad", "settings"].includes(it.id)) Quickshell.execDetached(["gtk-launch", it.id, ...l]);
        else return false;
        return true;
    }

    // ── in the background ── no window, but still there: a tray icon or a music player
    readonly property var background: {
        const names = [...SystemTray.items.values].reduce((a, t) => a.concat([t.id, t.title, t.tooltipTitle]), []).concat([...Mpris.players.values].reduce((a, p) => a.concat([p.desktopEntry, p.identity]), [])).filter(n => n).map(n => String(n).toLowerCase());
        return Prefs.dockPinned.filter(id => {
            const n = [id, id.split(".").pop(), DesktopEntries.byId(id)?.name ?? "", DesktopEntries.byId(id)?.startupClass ?? ""].filter(x => x.length > 2).map(x => x.toLowerCase());
            return names.some(a => n.some(b => a === b || a.startsWith(b + "_") || a.startsWith(b + "-") || a.startsWith(b + " ")));
        });
    }
    function stop(id: string): void {
        const p = [...Mpris.players.values].find(x => x.canQuit && (Apps.matches(id, x.desktopEntry) || Apps.matches(id, x.identity)));
        if (p) { p.quit(); return; }
        const exe = (DesktopEntries.byId(id)?.command ?? [])[0]?.split("/").pop();
        if (exe && !/^(env|sh|bash|flatpak|gtk-launch)$/.test(exe)) Quickshell.execDetached(["sh", "-c", 'pkill -TERM -i -x -u "$(id -u)" -- "$1"', "sh", exe.slice(0, 15)]);
    }
}
