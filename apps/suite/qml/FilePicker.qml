import QtQuick
import Kit
// pick.show({ mode: "open" | "save" | "folder", title, dir, name, globs, multi, types: [[label, ".ext"]…], done: paths => … })
Sheet {
    id: s
    property var o: ({})
    property var asker
    property string dir: ""
    property var items: []
    property string error: ""
    property var sel: []
    property bool hidden: false
    readonly property bool saving: o.mode === "save"
    readonly property bool folders: o.mode === "folder"
    w: 720
    title: o.title ?? (saving ? "Save" : folders ? "Choose a Folder" : "Open")
    function show(x) { o = x; sel = []; filt.text = ""; go(x.dir && Sys.exists(x.dir) ? x.dir : Os.setting("lastDir", Sys.folder("documents"))); nm.text = x.name ?? ""; open = true; if (x.mode === "save") { nm.input.forceActiveFocus(); const i = nm.text.lastIndexOf("."); nm.input.select(0, i > 0 ? i : nm.text.length); } else filt.input.forceActiveFocus(); }
    function go(d) { const r = Sys.list(d, o.globs ?? [], hidden); dir = d; error = r.error; items = r.items; sel = []; list.positionViewAtBeginning(); }
    readonly property var shown: items.filter(i => (!folders || i.dir) && (filt.text === "" || i.name.toLowerCase().includes(filt.text.toLowerCase())))
    function pick(i, add) { if (i.dir && !folders) { sel = []; return; } if (!i.ok && !saving) return; if (saving) { if (!i.dir) nm.text = i.name; return; } sel = add && o.multi ? (sel.includes(i.path) ? sel.filter(p => p !== i.path) : sel.concat([i.path])) : [i.path]; }
    function finish(p) { Os.setSetting("lastDir", dir); open = false; o.done(p); }
    function ok() {
        if (saving) {
            let n = nm.text.trim(); if (!n || n.includes("/")) return;
            const p = (dir === "/" ? "" : dir) + "/" + n;
            if (Sys.exists(p)) asker.show({ title: `“${n}” already exists`, text: "Replacing it overwrites its current contents.", buttons: [{ text: "Cancel", cancel: true }, { text: "Replace", danger: true, primary: true, action: () => finish([p]) }] });
            else finish([p]);
        } else if (folders) finish([sel[0] ?? dir]);
        else if (sel.length) finish(sel);
        else if (shown.length === 1 && filt.text) shown[0].dir ? go(shown[0].path) : finish([shown[0].path]);
    }
    Row {
        width: parent.width; spacing: 6
        IconBtn { icon: "arrow_upward"; tip: "Enclosing folder"; enabled: s.dir !== "/"; onClicked: s.go(Sys.dirName(s.dir)) }
        Txt { width: parent.width - 30 * 3 - 200 - 24; height: 28; text: s.dir.replace(Os.home, "~").split("/").filter(x => x).join("  ›  ") || "Computer"; elide: Text.ElideLeft; font.weight: Font.Medium }
        IconBtn { icon: s.hidden ? "visibility" : "visibility_off"; tip: "Hidden files"; onClicked: { s.hidden = !s.hidden; s.go(s.dir); } }
        IconBtn { icon: "create_new_folder"; tip: "New folder"; onClicked: s.asker.show({ title: "New Folder", field: "untitled folder", buttons: [{ text: "Cancel", cancel: true }, { text: "Create", primary: true, action: n => { if (n && !n.includes("/")) { Sys.mkdir(s.dir + "/" + n); s.go(s.dir + "/" + n); } } }] }) }
        Field { id: filt; width: 200; icon: "search"; placeholder: "Filter"; clearable: true; onAccepted: s.ok(); onEscaped: s.close(); input.Keys.onDownPressed: list.forceActiveFocus() }
    }
    Row {
        width: parent.width; height: 330; spacing: 10
        Column { width: 150; spacing: 1; Repeater { model: Sys.places(); SideRow { required property var modelData; icon: modelData.icon; text: modelData.name; active: s.dir === modelData.path; onClicked: s.go(modelData.path) } } }
        Rectangle {
            width: parent.width - 160; height: parent.height; radius: 10; color: Theme.dark ? Qt.rgba(0, 0, 0, 0.22) : "white"; border.width: 1; border.color: Theme.separator; clip: true
            ListView {
                id: list
                anchors { fill: parent; margins: 4 }
                model: s.shown; clip: true; boundsBehavior: Flickable.StopAtBounds
                Keys.onReturnPressed: { const i = s.shown[currentIndex]; if (i) i.dir ? s.go(i.path) : (s.pick(i), s.ok()); }
                Keys.onEscapePressed: s.close()
                onCurrentIndexChanged: if (activeFocus && s.shown[currentIndex]) s.pick(s.shown[currentIndex])
                delegate: Hover {
                    id: d
                    required property var modelData
                    required property int index
                    width: list.width; height: 26; radius: 6
                    active: s.sel.includes(modelData.path); activeColor: Theme.accent
                    opacity: modelData.ok || s.saving ? 1 : 0.38
                    readonly property color ink: active ? Theme.accentInk : Theme.text
                    Sym { x: 6; anchors.verticalCenter: parent.verticalCenter; size: 17; fill: 1; text: d.modelData.dir ? "folder" : "draft"; color: d.active ? Theme.accentInk : d.modelData.dir ? Theme.accent : Theme.text3 }
                    Txt { x: 30; width: parent.width - 240; anchors.verticalCenter: parent.verticalCenter; text: d.modelData.name; color: d.ink; elide: Text.ElideMiddle }
                    Txt { anchors { right: parent.right; rightMargin: 110; verticalCenter: parent.verticalCenter } text: d.modelData.dir ? "" : Os.bytes(d.modelData.size); font.pixelSize: 11; color: d.active ? Theme.accentInk : Theme.text2 }
                    Txt { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: Qt.formatDate(d.modelData.time, "d MMM yyyy"); font.pixelSize: 11; color: d.active ? Theme.accentInk : Theme.text2 }
                    onClicked: m => { list.currentIndex = index; s.pick(modelData, m.modifiers & Qt.ControlModifier); }
                    mouse.onDoubleClicked: { if (modelData.dir) s.go(modelData.path); else if (modelData.ok || s.saving) { s.pick(modelData); s.ok(); } }
                }
            }
            ScrollBar { flick: list }
            Txt { anchors.centerIn: parent; visible: s.shown.length === 0; text: s.error || (filt.text ? "No matches" : "This folder is empty"); color: Theme.text3 }
        }
    }
    Item {
        width: parent.width; height: 28
        Field { id: nm; visible: s.saving; width: parent.width - 260; placeholder: "File name"; onAccepted: s.ok(); onEscaped: s.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: s.close() } Btn { text: s.saving ? "Save" : s.folders ? "Choose" : "Open"; primary: true; enabled: s.saving ? nm.text.trim() !== "" : s.folders || s.sel.length > 0; onClicked: s.ok() } }
    }
}
