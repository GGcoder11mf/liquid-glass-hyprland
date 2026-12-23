pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The shelf: things put down in the middle of a drag, to be picked up again somewhere else (Huawei calls it the
// Transfer Station). Shake what you are dragging, or hold it at the top of the screen, and the shelf comes down.
// It only remembers where files are; nothing is copied or moved.
Singleton {
    id: root
    property var items: []                   // { id, kind: file | link | text, url, text, name, pic }
    property bool open: false
    property bool carrying: false            // something is being dragged right now
    property bool taking: false              // … out of the shelf
    property int seq: 0
    readonly property int leaveMs: 230
    readonly property ListModel keys: ListModel {}                // the ids again, as a list that views can animate
    onItemsChanged: {
        const ids = items.map(i => i.id);
        if (!ids.length) keys.clear();
        for (let k = keys.count - 1; k >= 0; k--) if (!ids.includes(keys.get(k).key)) keys.remove(k);
        for (let k = keys.count; k < ids.length; k++) keys.append({ key: ids[k] });
        if (ids.length) away.stop();
    }
    // it goes when the last thing has left it
    Timer { id: away; interval: root.leaveMs + 40; onTriggered: if (!root.items.length && !root.carrying) root.open = false }

    function name(url: string): string { return decodeURIComponent(url.replace(/\/+$/, "").split("/").pop()); }
    function add(kind: string, url: string, text: string): bool {
        if (items.some(i => i.url === url && i.text === text)) return false;
        if (items.length >= 24) items = items.slice(1);
        items = items.concat([{ id: ++seq, kind: kind, url: url, text: text, name: kind === "text" ? text.trim().split("\n")[0].slice(0, 80) : kind === "link" ? url.replace(/^https?:\/\/(www\.)?/, "").replace(/\/$/, "") : name(url),
            pic: kind === "file" && /\.(png|jpe?g|webp|gif|bmp|svg|avif)$/i.test(url) }]);
        return true;
    }
    function take(d: var): void {            // a DropEvent
        if (taking) return;
        const urls = (d.urls ?? []).map(String);
        // a picture from a web page: keep the picture itself, not only its address
        const html = d.hasHtml ? d.html : "", img = /<img\b[^>]*?\ssrc="(https?:[^"]+)"/i.exec(html);
        if (img && html.replace(/<[^>]*>/g, "").trim() === "") {
            const src = img[1].replace(/&amp;/g, "&");
            if (add("link", src, src)) fetcher.createObject(root, { key: seq, url: src });
            return;
        }
        if (urls.length) for (const u of urls) add(u.startsWith("file:") ? "file" : "link", u, u);
        else if (d.hasText && d.text.trim()) { const t = d.text.trim(); add(/^https?:\/\/\S+$/.test(t) ? "link" : "text", /^https?:\/\/\S+$/.test(t) ? t : "", d.text); }
    }
    function remove(id: int): void { items = items.filter(i => i.id !== id); if (!items.length) away.restart(); }
    function clear(): void { items = []; away.restart(); }
    function mime(list: var): var {
        const u = list.filter(i => i.url).map(i => i.url);
        const out = { "text/plain": list.map(i => i.kind === "file" ? decodeURIComponent(i.url.replace("file://", "")) : i.text).join("\n") };
        if (u.length) out["text/uri-list"] = u.join("\r\n") + "\r\n";
        return out;
    }
    Component {
        id: fetcher
        Process {
            id: f
            property int key
            property string url
            running: true
            command: [Quickshell.shellDir + "/../scripts/shelf-get.sh", url]
            stdout: StdioCollector {
                onStreamFinished: {
                    const p = text.trim();
                    if (p) root.items = root.items.map(i => i.id !== f.key ? i : { id: i.id, kind: "file", url: "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F"), text: p, name: root.name(encodeURI(p)), pic: true });
                }
            }
            onExited: Qt.callLater(() => f.destroy())
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name !== "custom" || !e.data.startsWith("macos-carry,") || !Prefs.shelf) return;
            const what = e.data.split(",")[1];
            if (what === "end") { root.carrying = false; if (!root.items.length) root.open = false; return; }
            root.carrying = true;
            if (!root.taking) root.open = true;
        }
    }
    IpcHandler {
        target: "shelf"
        function add(path: string): void { root.add(path.startsWith("/") ? "file" : /^https?:/.test(path) ? "link" : "text", path.startsWith("/") ? "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F") : /^https?:/.test(path) ? path : "", path); }
        function toggle(): void { root.open = !root.open; }
        function clear(): void { root.clear(); }
        function list(): string { return JSON.stringify(root.items); }
    }
}
