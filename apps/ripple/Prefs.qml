import QtQuick
import QtQuick.Dialogs
import Kit
Sheet {
    id: s
    required property var win
    readonly property var cfg: win.app.cfg
    property string page: "general"
    property bool def: false
    property var logins: []
    title: "Ripple Settings"; w: 560
    onOpenChanged: if (open) { def = Rip.isDefault(); look(); }
    onPageChanged: look()
    function look() { if (open && page === "passwords") Rip.allPasswords(l => s.logins = l); }
    onDismissed: win.cur?.view.forceActiveFocus()
    component Opt: Item { property string t; property string d: ""; property alias on: tg.checked; signal flip(bool v); width: parent?.width ?? 0; height: d ? 46 : 32; Txt { text: parent.t; y: parent.d ? 5 : 0; height: parent.d ? 18 : 32 } Txt { visible: parent.d !== ""; y: 23; width: parent.width - 60; text: parent.d; font.pixelSize: 11; color: Theme.text2 } Toggle { id: tg; anchors { right: parent.right; verticalCenter: parent.verticalCenter } onToggled: v => parent.flip(v) } Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: Theme.separator } }
    component Pick: Item { property string t; property alias options: sg.options; property alias value: sg.value; signal pick(var v); width: parent?.width ?? 0; height: 38; Txt { text: parent.t; height: 38 } Segmented { id: sg; anchors { right: parent.right; verticalCenter: parent.verticalCenter } onPicked: v => parent.pick(v) } Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: Theme.separator } }
    component Note: Txt { width: parent?.width ?? 0; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.text2; font.pixelSize: 11 }
    Segmented { anchors.horizontalCenter: parent.horizontalCenter; value: s.page; onPicked: v => s.page = v; options: [{ value: "general", label: "General" }, { value: "look", label: "Look" }, { value: "privacy", label: "Privacy" }, { value: "passwords", label: "Passwords" }, { value: "extras", label: "Extensions" }, { value: "import", label: "Import" }] }
    Column { visible: s.page === "general"; width: parent.width
        Opt { t: "Default web browser"; d: "Links from other apps open in Ripple"; on: s.def; onFlip: v => { if (v) { Rip.makeDefault(); s.def = true; } else s.win.toast("Choose another browser in its own settings to change this."); } }
        Pick { t: "Search with"; value: s.cfg.engine; options: s.win.app.engines.map(e => ({ value: e[1], label: e[0] })); onPick: v => s.cfg.put("engine", v) }
        Opt { t: "Search suggestions"; d: "Sends what you type to DuckDuckGo; never in private windows"; on: s.cfg.suggest; onFlip: v => s.cfg.put("suggest", v) }
        Opt { t: "Reopen tabs from last time"; on: s.cfg.restore; onFlip: v => s.cfg.put("restore", v) }
        Opt { t: "Let videos start by themselves"; on: s.cfg.autoplay; onFlip: v => s.cfg.put("autoplay", v) }
        Opt { t: "Ask where to save each download"; on: s.cfg.askSave; onFlip: v => s.cfg.put("askSave", v) } }
    Column { visible: s.page === "look"; width: parent.width
        Pick { t: "Tabs"; value: s.cfg.vertical; options: [{ value: false, label: "Across the top" }, { value: true, label: "In the sidebar" }]; onPick: v => { s.cfg.put("vertical", v); if (v) { s.win.lib.page = "tabs"; s.win.side = true; } } }
        Opt { t: "Group tabs by topic"; d: "By themselves, once three are about the same thing. Worked out on this PC"; on: s.cfg.autoGroup; onFlip: v => { s.cfg.put("autoGroup", v); s.win.sortSoon(); } }
        Opt { t: "Bookmarks bar"; on: s.cfg.marksBar; onFlip: v => s.cfg.put("marksBar", v) }
        Opt { t: "Full address in the address bar"; on: s.cfg.fullUrl; onFlip: v => s.cfg.put("fullUrl", v) }
        Opt { t: "Dark websites"; d: "Darkens pages that have no dark look, while the desktop is dark"; on: s.cfg.forceDark; onFlip: v => s.cfg.put("forceDark", v) }
        Pick { t: "Page zoom"; value: s.cfg.zoom; options: [0.9, 1, 1.1, 1.25, 1.5].map(z => ({ value: z, label: Math.round(z * 100) + "%" })); onPick: v => s.cfg.put("zoom", v) }
        Pick { t: "Reader text"; value: s.cfg.readerSize; options: [16, 18, 20, 23].map((z, i) => ({ value: z, label: ["Small", "Normal", "Large", "Larger"][i] })); onPick: v => s.cfg.put("readerSize", v) }
        Pick { t: "Reader font"; value: s.cfg.readerSerif; options: [{ value: true, label: "Serif" }, { value: false, label: "Sans" }]; onPick: v => s.cfg.put("readerSerif", v) } }
    Column { visible: s.page === "privacy"; width: parent.width; spacing: 0
        Opt { t: "Block ads and trackers"; d: Rip.filterCount ? Rip.filterCount.toLocaleString(Qt.locale(), "f", 0) + " rules from EasyList, EasyPrivacy and Fanboy’s cookie list" : "Filter lists haven’t been downloaded yet"; on: Rip.blocking; onFlip: v => Rip.blocking = v }
        Opt { t: "Always use encrypted connections"; d: "Tries HTTPS first and asks before using HTTP"; on: Rip.httpsOnly; onFlip: v => Rip.httpsOnly = v }
        Opt { t: "JavaScript"; d: "Most websites need this"; on: s.cfg.js; onFlip: v => s.cfg.put("js", v) }
        Item { width: 1; height: 10 }
        Row { spacing: 8; Btn { text: "Update Filters"; onClicked: Rip.updateFilters(true) } Btn { text: "Clear History"; onClicked: Rip.clearHistory(0) } Btn { text: "Clear Cookies and Cache"; danger: true; onClicked: Rip.clearData() } } }
    Column { visible: s.page === "passwords"; width: parent.width; spacing: 6
        Opt { t: "Offer to save passwords"; d: "Kept in the system keyring, never in Ripple’s own files"; on: s.cfg.savePasswords; onFlip: v => s.cfg.put("savePasswords", v) }
        ListView { width: parent.width; height: Math.min(240, count * 34); clip: true; model: s.logins; delegate: Item { id: lg; required property var modelData; width: ListView.view.width; height: 34; Favicon { y: 9; host: lg.modelData.origin.replace(/^[a-z]+:\/\//, "") } Txt { x: 26; height: 34; width: parent.width * 0.45; text: lg.modelData.origin.replace(/^[a-z]+:\/\//, "") } Txt { x: parent.width * 0.52; height: 34; width: parent.width * 0.4; text: lg.modelData.user; color: Theme.text2 } IconBtn { anchors.right: parent.right; y: 4; icon: "delete"; size: 16; onClicked: { Rip.removePassword(lg.modelData.origin, lg.modelData.user); s.logins = s.logins.filter(x => x !== lg.modelData); } } } }
        Note { visible: !s.logins.length; text: "No saved passwords." }
        Btn { text: "Open Passwords…"; onClicked: Os.run(Os.home + "/.local/bin/rice-suite", ["passwords"]) } }
    Column { visible: s.page === "extras"; width: parent.width; spacing: 8
        Note { text: "Ripple runs the page scripts and styles of Chrome extensions, from a folder, .zip or .crx. Extensions that rely on a toolbar button or a background part won’t fully work. Userscripts: put .user.js files in ~/.local/share/macos-rice/ripple/scripts." }
        Repeater { model: Rip.extensions; Item { id: ex; required property var modelData; width: parent.width; height: 40; Sym { y: 10; text: "extension"; color: Theme.accent } Txt { x: 30; height: ex.modelData.note ? 24 : 40; width: parent.width - 120; text: ex.modelData.name } Txt { x: 30; y: 21; visible: !!ex.modelData.note; width: parent.width - 120; text: ex.modelData.note; font.pixelSize: 11; color: Theme.text2 } Toggle { x: parent.width - 72; y: 11; checked: ex.modelData.on; onToggled: v => Rip.toggleExtension(ex.modelData.id, v) } IconBtn { anchors.right: parent.right; y: 6; icon: "delete"; size: 16; onClicked: Rip.removeExtension(ex.modelData.id) } } }
        Row { spacing: 8; Btn { text: "Add Folder…"; onClicked: fd.open() } Btn { text: "Add Zip…"; onClicked: zd.open() } }
        FolderDialog { id: fd; onAccepted: Rip.addExtension(decodeURIComponent(String(selectedFolder).slice(7))) }
        FileDialog { id: zd; nameFilters: ["Extensions (*.zip *.crx)"]; onAccepted: Rip.addExtension(decodeURIComponent(String(selectedFile).slice(7))) } }
    Column { visible: s.page === "import"; width: parent.width; spacing: 8
        Note { text: "Copies bookmarks and history into Ripple. The other browser isn’t changed, and passwords aren’t copied." }
        Repeater { model: Rip.importable; Item { id: im; required property var modelData; width: parent.width; height: 36; Txt { height: 36; text: im.modelData.name } Btn { anchors.right: parent.right; y: 4; text: "Import"; onClicked: s.win.toast(Rip.import(im.modelData.id)) } } }
        Note { visible: !Rip.importable.length; text: "No other browser found on this PC." } }
    Btn { anchors.right: parent.right; text: "Done"; primary: true; onClicked: s.close() }
}
