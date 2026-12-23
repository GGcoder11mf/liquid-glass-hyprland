import QtQuick
import Kit
// side panel: tabs, bookmarks, history, downloads
Item {
    id: l
    required property var win
    property string page: "tabs"
    property var hist: []
    property string q: ""
    function still() { hs.restart(); }
    function load() { if (page === "history") hist = Rip.history(q, 400); }
    onPageChanged: { q = ""; load(); } onQChanged: load(); onVisibleChanged: if (visible) load()
    Connections { target: Rip; function onHistoryChanged() { l.load(); } }
    Segmented { id: seg; x: 10; y: 4; value: l.page; options: [{ value: "tabs", icon: "tab", tip: "Tabs" }, { value: "marks", icon: "star", tip: "Bookmarks" }, { value: "history", icon: "history", tip: "History" }, { value: "downloads", icon: "download", tip: "Downloads" }]; onPicked: v => l.page = v }
    IconBtn { anchors { right: parent.right; rightMargin: 8 } y: 4; icon: l.page === "tabs" ? "add" : l.page === "history" ? "delete_sweep" : l.page === "downloads" ? "folder_open" : "bookmark_add"; tip: ({ tabs: "New tab", history: "Clear history…", downloads: "Open Downloads", marks: "Bookmark this page" })[l.page]
        onClicked: { if (l.page === "tabs") l.win.add("", {}); else if (l.page === "history") l.win.menu.popupAt(this, [["Last Hour", 1], ["Today", 24], ["Last Week", 168], ["All History", 0]].map(x => ({ text: x[0], action: () => Rip.clearHistory(x[1]) }))); else if (l.page === "downloads") Os.open(Os.home + "/Downloads"); else l.win.mark(); } }
    Field { id: find; visible: l.page === "marks" || l.page === "history"; x: 10; y: 40; width: parent.width - 20; icon: "search"; placeholder: l.page === "marks" ? "Search bookmarks" : "Search history"; clearable: true; onTextChanged: l.q = text; Connections { target: l; function onPageChanged() { find.text = ""; } } }
    component Item_: Hover {
        id: it
        property string t
        property string s: ""
        property string ic: ""
        property string u: ""
        property bool closable: false
        signal gone
        width: ListView.view.width; height: s ? 42 : 30
        Favicon { x: 8; anchors.verticalCenter: parent.verticalCenter; icon: it.ic; host: it.u.replace(/^[a-z]+:\/\/([^\/:]+).*/, "$1") }
        Txt { x: 32; y: it.s ? 5 : 0; height: it.s ? 17 : 30; width: parent.width - (it.closable && it.hovered ? 60 : 40); text: it.t; font.pixelSize: 12 }
        Txt { x: 32; y: 21; height: 16; visible: it.s !== ""; width: parent.width - 40; text: it.s; font.pixelSize: 11; color: Theme.text2 }
        IconBtn { visible: it.closable && (it.hovered || hovered); anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } width: 22; height: 22; size: 14; icon: "close"; onClicked: it.gone() }
    }
    ListView {
        id: tl
        visible: l.page === "tabs"; anchors { fill: parent; topMargin: 42; margins: 8 } clip: true; model: l.win.model; spacing: 2; boundsBehavior: Flickable.StopAtBounds
        // headings come and go with the groups: rows only glide while no height changes
        displaced: Transition { id: gl; enabled: !hs.running; NumberAnimation { property: "y"; duration: Theme.med; easing.type: Easing.OutCubic } }
        Timer { id: hs; interval: Theme.med + 40; onTriggered: tl.forceLayout() }
        Connections { target: l.win; function onHeadsChanged() { if (tl.visible) { hs.restart(); Qt.callLater(tl.forceLayout); } } }
        delegate: Column {
            id: tr
            required property int key
            required property int index
            readonly property var p: l.win.pages[key]
            readonly property string head: l.win.heads[key] ?? ""
            width: ListView.view.width
            Hover {
                visible: tr.head !== ""; width: tr.width; height: 28
                onClicked: l.win.fold(tr.head, !l.win.folded[tr.head]); onRightClicked: l.win.groupMenu(tr.head, this)
                Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 5; color: Theme.accents[tr.head] ?? "transparent" }
                Txt { x: 26; width: parent.width - 54; height: 28; text: tr.head ? l.win.groupName(tr.head) : ""; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.text2 }
                Sym { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 16; color: Theme.text3; rotation: l.win.folded[tr.head] ? -90 : 0; Behavior on rotation { NumberAnimation { duration: Theme.med } } }
            }
            Item_ { readonly property int key: tr.key; readonly property var p: tr.p; visible: !l.win.hiddenTab(p); width: tr.width; t: p?.title ?? ""; ic: p?.icon ?? ""; u: p?.url ?? ""; closable: !p?.pinned; active: l.win.cur === p; onClicked: l.win.show(key); onMiddleClicked: l.win.closeKey(key); onGone: l.win.closeKey(key); onRightClicked: l.win.tabMenu(p)
                Rectangle { visible: !!parent.p?.group; width: 3; height: 18; radius: 2; x: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.accents[parent.p?.group] ?? "transparent" }
                Sym { visible: parent.p?.pinned ?? false; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "keep"; size: 13; fill: 1; color: Theme.text3 } }
        }
    }
    ListView {
        visible: l.page === "marks"; anchors { fill: parent; topMargin: 76; margins: 8 } clip: true; spacing: 1; boundsBehavior: Flickable.StopAtBounds
        model: Rip.bookmarks.filter(b => (b.title + b.url + b.folder).toLowerCase().includes(l.q.toLowerCase())).sort((a, b) => (a.folder ?? "").localeCompare(b.folder ?? ""))
        delegate: Column { id: mk; required property var modelData; required property int index; width: ListView.view.width
            Txt { visible: !!mk.modelData.folder && mk.ListView.view.model[mk.index - 1]?.folder !== mk.modelData.folder; height: 28; leftPadding: 8; text: mk.modelData.folder ?? ""; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.text2 }
            Item_ { readonly property var modelData: mk.modelData; width: mk.width; t: modelData.title; ic: modelData.icon ?? ""; u: modelData.url; closable: true; onClicked: m => m.modifiers & Qt.ControlModifier ? l.win.add(u, { bg: true }) : l.win.cur.go(u); onMiddleClicked: l.win.add(u, { bg: true }); onGone: Rip.unbookmark(u); onRightClicked: l.win.menu.popup([{ text: "Open in New Tab", icon: "tab", action: () => l.win.add(modelData.url, { bg: true }) }, { text: "Edit…", icon: "edit", action: () => l.win.mark(modelData) }, { text: "Copy Address", icon: "link", action: () => Os.copyText(modelData.url) }, { sep: true }, { text: "Remove", icon: "delete", danger: true, action: () => Rip.unbookmark(modelData.url) }]) } }
    }
    ListView {
        visible: l.page === "history"; anchors { fill: parent; topMargin: 76; margins: 8 } clip: true; spacing: 1; model: l.hist; boundsBehavior: Flickable.StopAtBounds
        delegate: Column { id: hc; required property var modelData; required property int index; width: ListView.view.width; readonly property string day: Qt.formatDate(modelData.time, "dddd, d MMMM"); Txt { visible: hc.index === 0 || Qt.formatDate(l.hist[hc.index - 1]?.time, "dddd, d MMMM") !== hc.day; height: 28; leftPadding: 8; text: hc.day === Qt.formatDate(new Date(), "dddd, d MMMM") ? "Today" : hc.day; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.text2 }
            Item_ { width: hc.width; t: hc.modelData.title || hc.modelData.url; s: Qt.formatTime(hc.modelData.time, "h:mm ap") + " · " + String(hc.modelData.url).replace(/^https?:\/\/(www\.)?/, ""); ic: hc.modelData.icon ?? ""; u: hc.modelData.url; closable: true; onClicked: m => m.modifiers & Qt.ControlModifier ? l.win.add(u, { bg: true }) : l.win.cur.go(u); onMiddleClicked: l.win.add(u, { bg: true }); onGone: Rip.forget(u) } }
    }
    ListView {
        visible: l.page === "downloads"; anchors { fill: parent; topMargin: 42; margins: 8 } clip: true; spacing: 2; model: l.win.app.downs; boundsBehavior: Flickable.StopAtBounds
        delegate: Hover { id: d; required property var modelData; width: ListView.view.width; height: 50; onClicked: if (modelData.done) Os.open(modelData.path)
            Sym { x: 8; anchors.verticalCenter: parent.verticalCenter; text: d.modelData.failed ? "error" : d.modelData.done ? "check_circle" : "downloading"; size: 20; color: d.modelData.failed ? Theme.red : d.modelData.done ? Theme.green : Theme.accent }
            Txt { x: 36; y: 5; width: parent.width - 92; text: d.modelData.name; elide: Text.ElideMiddle }
            Txt { x: 36; y: 24; width: parent.width - 92; font.pixelSize: 11; color: Theme.text2; text: d.modelData.note }
            Rectangle { visible: !d.modelData.done && !d.modelData.failed; x: 36; y: 42; width: parent.width - 48; height: 3; radius: 2; color: Theme.fill; Rectangle { height: 3; radius: 2; color: Theme.accent; width: parent.width * d.modelData.part } }
            Row { anchors { right: parent.right; rightMargin: 4 } y: 8; IconBtn { width: 24; height: 24; size: 15; visible: d.modelData.live; icon: d.modelData.paused ? "play_arrow" : "pause"; onClicked: d.modelData.toggle() } IconBtn { width: 24; height: 24; size: 15; icon: d.modelData.live ? "close" : d.modelData.done ? "search" : "refresh"; tip: d.modelData.live ? "Cancel" : d.modelData.done ? "Show in folder" : "Try again"; onClicked: d.modelData.live ? d.modelData.stop() : d.modelData.done ? Os.run("rice-cove", ["--select", d.modelData.path]) : l.win.add(d.modelData.from, {}) } } }
        Txt { visible: !l.win.app.downs.length; anchors.centerIn: parent; text: "Nothing downloaded yet"; color: Theme.text3 }
    }
}
