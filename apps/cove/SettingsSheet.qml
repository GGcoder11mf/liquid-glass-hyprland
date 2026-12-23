import QtQuick
import Kit
Sheet {
    id: s
    required property var win
    readonly property var cfg: win.app.cfg
    property bool def: false
    title: "Cove Settings"; w: 440
    onOpenChanged: if (open) def = Fs.isDefaultManager()
    onDismissed: win.pane.focusView()
    component Opt: Item { property string t; property alias on: tg.checked; signal flip(bool v); width: parent.width; height: 30; Txt { text: parent.t; height: 30 } Toggle { id: tg; anchors.right: parent.right; y: 6; onToggled: v => parent.flip(v) } Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: Theme.separator } }
    Column {
        width: parent.width
        Opt { t: "Default file manager"; on: s.def; onFlip: v => { Fs.makeDefaultManager(v); s.def = v; } }
        Opt { t: "Open with a single click"; on: s.cfg.single; onFlip: v => s.cfg.put("single", v) }
        Opt { t: "Ask before moving to the Trash"; on: s.cfg.confirmTrash; onFlip: v => s.cfg.put("confirmTrash", v) }
        Opt { t: "Folders first"; on: s.cfg.foldersFirst; onFlip: v => s.cfg.put("foldersFirst", v) }
        Opt { t: "Hidden files"; on: s.cfg.hidden; onFlip: v => s.cfg.put("hidden", v) }
        Opt { t: "File extensions"; on: s.cfg.extensions; onFlip: v => s.cfg.put("extensions", v) }
        Opt { t: "Previews on icons"; on: s.cfg.previews; onFlip: v => s.cfg.put("previews", v) }
        Opt { t: "Path bar"; on: s.cfg.pathBar; onFlip: v => s.cfg.put("pathBar", v) }
    }
    Item { width: parent.width; height: 28; Txt { text: "New windows open"; height: 28 } Segmented { anchors.right: parent.right; value: s.cfg.startAt === "recents:" ? "recents:" : s.cfg.startAt === Os.home ? Os.home : "x"; options: [{ value: Os.home, label: "Home" }, { value: "recents:", label: "Recents" }, { value: "x", label: "This Folder" }]; onPicked: v => s.cfg.put("startAt", v === "x" ? (s.win.pane.virt ? Os.home : s.win.pane.loc) : v) } }
    Item { width: parent.width; height: 24; Txt { text: "Icon size"; height: 24 } Slide { anchors.right: parent.right; y: 2; width: 200; from: 32; to: 256; value: s.cfg.iconSize; onMoved: v => s.cfg.put("iconSize", Math.round(v / 4) * 4) } }
    Btn { anchors.right: parent.right; text: "Done"; primary: true; onClicked: s.close() }
}
