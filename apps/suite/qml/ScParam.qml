import QtQuick
import Kit
// A value inside a sentence. Texts are typed in place; the rest opens a list.
Rectangle {
    id: p
    property var ed                          // ScEditor
    property var def                         // { k, type, def, opt }
    property var value
    signal gave(var v)
    readonly property bool typed: ["text", "num", "file", "folder"].includes(def.type)
    readonly property string shown: def.type === "pick" ? (def.opt.find(o => o[0] === value)?.[1] ?? "…") : def.type === "app" ? (ed.win.apps.find(a => a.id === value)?.name ?? (value || "App")) : def.type === "shortcut" ? (ed.win.all.find(s => s.id === value)?.name ?? "Shortcut") : def.type === "focus" ? (value === "" ? "nothing" : (Os.prefs.focusModes ?? []).find(m => m.id === value)?.name ?? "Do Not Disturb") : String(value ?? "")
    readonly property bool token: typed && /^\{[^{}]+\}$/.test(String(value ?? ""))
    implicitHeight: 24; radius: 8
    implicitWidth: typed ? Math.max(def.type === "num" ? 34 : 60, Math.min(ed.fieldMax, Math.max(m.advanceWidth, t.text === "" ? h.implicitWidth : 0) + 18 + (plus.visible ? 18 : 0))) : Math.min(ed.fieldMax, l.implicitWidth + 34)
    color: t.activeFocus ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : "white") : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, ma.containsMouse || hv.hovered ? 0.30 : 0.18)
    border.width: t.activeFocus ? 1.5 : 0; border.color: Theme.accent
    HoverHandler { id: hv }
    TextMetrics { id: m; font: t.font; text: t.text }
    TextInput {
        id: t
        visible: p.typed; anchors { fill: parent; leftMargin: 9; rightMargin: plus.visible ? 24 : 7 }
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; renderType: Text.NativeRendering
        color: activeFocus ? Theme.text : p.ed.link; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
        text: String(p.value ?? "")
        onTextEdited: p.gave(p.def.type === "num" && text !== "" && !isNaN(Number(text)) ? Number(text) : text)
        onActiveFocusChanged: if (!activeFocus) cursorPosition = 0
        Keys.onEscapePressed: p.ed.leave()
        Keys.onReturnPressed: p.ed.leave()
        HoverHandler { cursorShape: Qt.IBeamCursor }
        Txt { id: h; visible: t.text === ""; anchors.verticalCenter: parent.verticalCenter; text: ({ file: "File", folder: "Folder", num: "0" })[p.def.type] ?? "text"; color: Theme.text3 }
    }
    // what can stand here instead of typed words
    Sym {
        id: plus
        visible: p.typed && (hv.hovered || t.activeFocus); anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
        text: p.def.type === "folder" || p.def.type === "file" ? "folder_open" : "add_circle"; size: 16; color: pm.containsMouse ? Theme.text : Theme.text2
        MouseArea { id: pm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.offer() }
    }
    function put(s: string): void { if (def.type === "text") { t.forceActiveFocus(); if (t.text === "{Result}" || t.text === "https://") t.text = ""; t.insert(t.cursorPosition, s); p.gave(t.text); } else p.gave(s); }
    function offer(): void {
        const l = ed.tokens().map(x => ({ text: x[1], icon: x[2], action: () => p.put("{" + x[0] + "}") }));
        if (def.type === "file" || def.type === "folder") l.push({ sep: true }, { text: "Choose Folder…", icon: "folder", action: () => ed.win.picker.show({ mode: "folder", title: "Choose a Folder", dir: Os.home, done: r => p.gave(r[0].replace(Os.home, "~")) }) });
        if (def.type === "file") l.push({ text: "Choose File…", icon: "description", action: () => ed.win.picker.show({ mode: "open", title: "Choose a File", dir: Os.home, done: r => p.gave(r[0].replace(Os.home, "~")) }) });
        ed.win.menu.popup(l);
    }
    Txt { id: l; visible: !p.typed; x: 9; height: parent.height; width: parent.width - 28; text: p.shown; font.weight: Font.Medium; color: p.ed.link }
    Sym { visible: !p.typed; anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } text: "unfold_more"; size: 15; color: p.ed.link }
    MouseArea {
        id: ma
        anchors.fill: parent; enabled: !p.typed; hoverEnabled: true
        onClicked: {
            if (p.def.type === "pick") p.ed.win.menu.popupAt(p, p.def.opt.map(o => ({ text: o[1], checked: o[0] === p.value, action: () => p.gave(o[0]) })));
            else if (p.def.type === "app") p.ed.win.chooseApp(v => p.gave(v));
            else if (p.def.type === "shortcut") p.ed.win.menu.popupAt(p, p.ed.win.all.filter(s => s.id !== p.ed.sc.id).map(s => ({ text: s.name, icon: s.icon, action: () => p.gave(s.id) })).concat(p.ed.win.all.length < 2 ? [{ text: "No other shortcuts yet", enabled: false }] : []));
            else p.ed.win.menu.popupAt(p, [{ text: "nothing", checked: p.value === "", action: () => p.gave("") }].concat((Os.prefs.focusModes ?? [{ id: "dnd", name: "Do Not Disturb" }]).map(m => ({ text: m.name, icon: m.icon, checked: m.id === p.value, action: () => p.gave(m.id) }))));
        }
    }
}
