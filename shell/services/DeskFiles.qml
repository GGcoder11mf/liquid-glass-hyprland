pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel

// What lies on the desktop (~/Desktop). modules/DeskIcons.qml shows it.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("RICE_DESKTOP") || Quickshell.env("HOME") + "/Desktop"
    property var files: []                   // { path, name, title, url, dir, pic, icon, kind, app }
    property var apps: ({})                  // path of a .desktop file → { name, icon }
    property var sel: []                     // selected paths
    property string renaming: ""
    property string open: ""                 // the pile that is spread out
    readonly property var kinds: ["Folders", "Applications", "Images", "Movies", "Music", "PDF Documents", "Documents", "Archives", "Other"]
    function kindOf(n: string, d: bool): string {
        if (d) return "Folders";
        const e = n.split(".").pop().toLowerCase();
        for (const [k, r] of [["Applications", /^(desktop|appimage)$/], ["Images", /^(png|jpe?g|webp|gif|svg|bmp|avif|heic|tiff?)$/], ["Movies", /^(mp4|mkv|webm|mov|avi|m4v)$/], ["Music", /^(mp3|flac|ogg|wav|m4a|opus)$/], ["PDF Documents", /^pdf$/], ["Documents", /^(txt|md|docx?|odt|rtf|xlsx?|ods|csv|pptx?|odp|html?)$/], ["Archives", /^(zip|7z|rar|tar|gz|xz|zst|iso|deb)$/]]) if (r.test(e)) return k;
        return "Other";
    }
    FolderListModel {
        id: f
        folder: "file://" + root.dir.split("/").map(encodeURIComponent).join("/")
        showDirs: true; showHidden: false; sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready) later.restart()
        onRowsInserted: later.restart()
        onRowsRemoved: later.restart()
        onModelReset: later.restart()
        onDataChanged: later.restart()
    }
    Timer { id: later; interval: 50; onTriggered: root.read() }
    function read(): void {
        const l = [];
        for (let i = 0; i < Math.min(f.count, 200); i++) {
            const n = f.get(i, "fileName"), p = f.get(i, "filePath"), d = f.get(i, "fileIsDir"), app = !d && n.endsWith(".desktop");
            l.push({ path: p, name: n, title: app ? apps[p]?.name || n.slice(0, -8) : n, url: String(f.get(i, "fileUrl")), dir: d, pic: !d && /\.(png|jpe?g|webp|gif|svg|bmp|avif)$/i.test(n), icon: app ? apps[p]?.icon ?? "" : "", kind: kindOf(n, d), app: app });
        }
        files = l;
        sel = sel.filter(p => l.some(x => x.path === p));
        if (l.some(x => x.app && !apps[x.path])) look.running = true;
    }
    Process {
        id: look
        command: ["sh", "-c", 'for f in "$1"/*.desktop; do [ -f "$f" ] || continue; printf "%s\\t%s\\t%s\\n" "$f" "$(sed -n "s/^Name=//p" "$f" | head -1)" "$(sed -n "s/^Icon=//p" "$f" | head -1)"; done', "sh", root.dir]
        stdout: StdioCollector { onStreamFinished: { const o = {}; for (const l of text.split("\n")) { const [p, n, i] = l.split("\t"); if (p) o[p] = { name: n || "", icon: i || "" }; } root.apps = o; root.read(); } }
    }
    function iconOf(x: var): string {
        if (x.app) return x.icon.startsWith("/") ? "file://" + x.icon : Quickshell.iconPath(x.icon || "application-x-executable", "application-x-executable");
        return Stacks.icon(x);
    }
    function find(p: string): var { return files.find(x => x.path === p) ?? null; }

    function openAll(l: var): void {
        for (const p of l) {
            const x = find(p);
            if (x?.app) Quickshell.execDetached(["sh", "-c", '[ -x "$1" ] && exec gio launch "$1"; exec "$HOME/.local/bin/rice-cove" --select "$1"', "sh", p]);
            else Menus.open(p);
        }
    }
    function trash(l: var): void { sel = []; Quickshell.execDetached(["gio", "trash", "--", ...l]); }
    function rename(p: string, to: string): void {
        renaming = "";
        const x = find(p); let n = to.trim().replace(/\//g, "∕");
        if (x?.app && !n.endsWith(".desktop")) { if (n === x.title) return; n += ".desktop"; }
        if (!x || !n || n === x.name || n === "." || n === "..") return;
        if (files.some(y => y.name === n)) { Shell.islandEvent("error", "That name is taken", n, Theme.orange); return; }
        Quickshell.execDetached(["mv", "-n", "-T", "--", p, dir + "/" + n]);
    }
    // dropped on the desktop, or on a folder that lies there. Nothing is overwritten
    function take(urls: var, into: string): bool {
        const to = into || dir, l = Stacks.local(urls).map(p => p.replace(/\/+$/, "")).filter(p => p !== to && p.slice(0, p.lastIndexOf("/")) !== to && !(to + "/").startsWith(p + "/"));
        if (!l.length) return false;
        Quickshell.execDetached(["mv", "-n", "-t", to, "--", ...l]);
        return true;
    }
    function mime(l: var): var { const f = l.map(find).filter(x => x); return { "text/uri-list": f.map(x => x.url).join("\r\n") + "\r\n", "text/plain": f.map(x => x.path).join("\n") }; }
    function menu(p: string): var {
        const l = sel.includes(p) ? sel : [p], one = l.length === 1;
        return [{ text: one ? "Open" : "Open " + l.length + " Items", icon: "open_in_new", action: () => openAll(l) },
            { text: "Show in Files", icon: "folder_open", action: () => Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-cove", "--select", ...l]) },
            { sep: true },
            { text: "Get Info", icon: "info", action: () => Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-cove", "--info", ...l]) },
            { text: "Rename", icon: "edit", enabled: one, action: () => renaming = p },
            { text: "Copy", icon: "content_copy", action: () => Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", mime(l)["text/uri-list"]]) },
            { text: "Put on the Shelf", icon: "inventory_2", action: () => { for (const q of l) Shelf.add("file", find(q).url, ""); Shelf.open = true; } },
            { sep: true },
            { text: "Move to Trash", icon: "delete", action: () => trash(l) }];
    }
}
