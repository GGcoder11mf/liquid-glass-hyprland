import QtQuick
import Kit
import "."
// Automations: when something happens, a shortcut runs. shell/services/Shortcuts.qml notices, scripts/shortcuts.py starts them.
// { id, type, sc, on, value, name, at: "HH:MM", days: [1 Mon … 7 Sun] }
Item {
    id: p
    property var win
    readonly property var types: [
        { t: "time", name: "Time of Day", icon: "schedule", color: "#ff9f0a", sub: "At 8 in the morning on weekdays" }, { t: "login", name: "Log In", icon: "login", color: "#0a84ff", sub: "When the desktop starts" },
        { t: "lock", name: "Lock", icon: "lock", color: "#7d7d85", sub: "When the screen is locked" }, { t: "unlock", name: "Unlock", icon: "lock_open", color: "#30b84f", sub: "When you come back" },
        { t: "app.open", name: "App Opens", icon: "open_in_new", color: "#0a84ff", sub: "When its first window appears", pick: "app" }, { t: "app.quit", name: "App Quits", icon: "cancel_presentation", color: "#ff453a", sub: "When its last window closes", pick: "app" },
        { t: "wifi", name: "Network", icon: "wifi", color: "#0a84ff", sub: "When you join a network", pick: "net" }, { t: "bt", name: "Bluetooth", icon: "bluetooth", color: "#0a84ff", sub: "When a device connects", pick: "bt" },
        { t: "file", name: "Folder", icon: "create_new_folder", color: "#32ade6", sub: "When a file lands in a folder", pick: "folder" }, { t: "disk", name: "Disk", icon: "usb", color: "#7d7d85", sub: "When a disk is connected" },
        { t: "focus", name: "Focus", icon: "dark_mode", color: "#5e5ce6", sub: "When a Focus is turned on or off", pick: "focus" }, { t: "full", name: "Full Screen", icon: "fullscreen", color: "#bf5af2", sub: "When a game or film fills the screen" }]
    readonly property var kind: types.reduce((m, t) => { m[t.t] = t; return m; }, {})
    function days(d: var): string { const k = (d ?? []).slice().sort().join(""); return k === "1234567" ? "every day" : k === "12345" ? "on weekdays" : k === "67" ? "at weekends" : k === "" ? "never" : "on " + d.slice().sort().map(x => ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][x - 1]).join(", "); }
    function clock(s: string): string { const [h, m] = s.split(":"); return Qt.formatTime(new Date(2000, 0, 1, h, m), Os.prefs.clock24h ?? true ? "HH:mm" : "h:mm ap"); }
    function words(a: var): string { switch (a.type) { case "time": return "At " + clock(a.at) + " " + days(a.days); case "app.open": return "When " + (a.name || "any app") + " opens"; case "app.quit": return "When " + (a.name || "any app") + " quits"; case "wifi": return "When you join " + (a.value || "any network"); case "bt": return "When " + (a.name || "any device") + " connects"; case "file": return "When a file lands in " + (a.value ?? "").replace(Os.home, "~"); case "focus": return a.value === "off" ? "When Focus is turned off" : "When " + (a.name || "any Focus") + " is turned on"; case "full": return "When something is full screen"; case "login": return "When you log in"; case "lock": return "When the screen locks"; case "unlock": return "When you unlock"; case "disk": return "When a disk is connected"; } return a.type; }
    property var cur: ({ type: "time", at: "08:00", days: [1, 2, 3, 4, 5], sc: "", on: true, value: "", name: "" })
    property bool picking: true
    function start(sc: string): void { if (!win.all.length) return win.tell("Make a shortcut first. Then it can run by itself."); cur = { type: "", at: "08:00", days: [1, 2, 3, 4, 5], sc: sc || win.all[0].id, on: true, value: "", name: "" }; picking = true; sh.open = true; }
    function open(a: var): void { cur = Object.assign({}, a); picking = false; sh.open = true; }
    function put(o: var): void { cur = Object.assign({}, cur, o); }
    function done(): void { if (cur.type === "file" && !cur.value) return win.say("Choose a folder first"); if (cur.type === "time" && !cur.days.length) return win.say("Choose at least one day"); const a = Object.assign({ id: win.id() }, cur); win.auto = win.auto.some(x => x.id === a.id) ? win.auto.map(x => x.id === a.id ? a : x) : win.auto.concat([a]); win.save(); sh.open = false; }
    Txt { x: 24; y: 10; height: 28; font.pixelSize: 17; font.weight: Font.Bold; text: "Automations" }
    IconBtn { anchors.right: parent.right; anchors.rightMargin: 16; y: 10; icon: "add"; size: 22; tip: "New Automation"; onClicked: p.start("") }
    ListView {
        id: l
        x: 24; y: 56; width: parent.width - 48; height: parent.height - y; clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds; bottomMargin: 16
        model: p.win.auto
        delegate: Rectangle {
            id: r
            required property var modelData
            readonly property var k: p.kind[modelData.type] ?? ({ icon: "help", color: "gray" })
            readonly property var sc: p.win.all.find(s => s.id === modelData.sc) ?? null
            width: l.width; height: 62; radius: 16; color: Theme.dark ? Qt.rgba(1, 1, 1, hv.containsMouse ? 0.105 : 0.075) : Qt.rgba(1, 1, 1, hv.containsMouse ? 0.75 : 0.6); border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)
            MouseArea { id: hv; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.LeftButton ? p.open(r.modelData) : p.win.menu.popup([{ text: "Edit", icon: "edit", action: () => p.open(r.modelData) }, { text: "Run Now", icon: "play_arrow", action: () => p.win.play(r.modelData.sc) }, { sep: true }, { text: "Delete", icon: "delete", danger: true, action: () => { p.win.auto = p.win.auto.filter(x => x.id !== r.modelData.id); p.win.save(); } }]) }
            Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; radius: 10; color: r.k.color; opacity: r.modelData.on ? 1 : 0.4; Sym { anchors.centerIn: parent; text: r.k.icon; size: 22; fill: 1; color: "white" } }
            Column { x: 64; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 134; spacing: 2; opacity: r.modelData.on ? 1 : 0.5; Txt { width: parent.width; text: p.words(r.modelData); font.weight: Font.DemiBold } Row { spacing: 5; Sym { text: r.sc?.icon ?? "help"; size: 15; fill: 1; color: r.sc?.color ?? Theme.text2 } Txt { height: 16; font.pixelSize: 12; color: Theme.text2; text: r.sc?.name ?? "Nothing" } } }
            Toggle { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; checked: !!r.modelData.on; onToggled: v => { p.win.auto = p.win.auto.map(x => x.id === r.modelData.id ? Object.assign({}, x, { on: v }) : x); p.win.save(); } }
        }
    }
    ScrollBar { flick: l }
    Column { visible: p.win.auto.length === 0; anchors.centerIn: parent; spacing: 10; width: 330; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "schedule"; size: 54; color: Theme.text3 } Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.15; color: Theme.text2; text: "An automation runs a shortcut by itself: at a time, when an app opens, when a file lands in a folder." } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "New Automation"; primary: true; onClicked: p.start("") } }
    Sheet {
        id: sh
        parent: p.win.menu.parent; w: 460; title: p.picking ? "When…" : (p.kind[p.cur.type]?.name ?? "")
        Grid {
            visible: p.picking; columns: 2; spacing: 6
            Repeater { model: p.types; Hover { required property var modelData; width: 209; height: 52; radius: 12; color: hovered ? Theme.fillHover : Theme.fill; onClicked: { p.put({ type: modelData.t, value: "", name: "" }); p.picking = false; } Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: 8; color: parent.modelData.color; Sym { anchors.centerIn: parent; text: parent.parent.modelData.icon; size: 19; fill: 1; color: "white" } } Column { x: 50; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter; Txt { width: parent.width; text: parent.parent.modelData.name; font.weight: Font.Medium } Txt { width: parent.width; text: parent.parent.modelData.sub; font.pixelSize: 11; color: Theme.text2 } } } }
        }
        Row {
            visible: !p.picking && p.cur.type === "time"; spacing: 10
            Txt { height: 28; text: "At" }
            Field { width: 74; text: p.cur.at; input.inputMask: "99:99"; onAccepted: p.done(); input.onTextEdited: { const m = text.match(/^(\d\d):(\d\d)$/); if (m && m[1] < 24 && m[2] < 60) p.put({ at: text }); } }
            Row { spacing: 4; Repeater { model: ["M", "T", "W", "T", "F", "S", "S"]; Hover { required property string modelData; required property int index; width: 28; height: 28; radius: 14; active: p.cur.days.includes(index + 1); activeColor: Theme.accent; color: active ? Theme.accent : Theme.fill; onClicked: p.put({ days: active ? p.cur.days.filter(d => d !== index + 1) : p.cur.days.concat([index + 1]).sort() }); Txt { anchors.centerIn: parent; text: parent.modelData; font.weight: Font.Medium; color: parent.active ? Theme.accentInk : Theme.text } } } }
        }
        Row {
            id: pr
            readonly property string k: p.kind[p.cur.type]?.pick ?? ""
            visible: !p.picking && k !== ""; spacing: 10
            Txt { height: 28; text: ({ app: "App", net: "Network", bt: "Device", folder: "Folder", focus: "Focus" })[pr.k] ?? "" }
            Btn { text: pr.k === "folder" ? (p.cur.value ? p.cur.value.replace(Os.home, "~") : "Choose…") : pr.k === "focus" && p.cur.value === "off" ? "Turned off" : p.cur.name || p.cur.value || "Any"
                onClicked: {
                    if (pr.k === "app") p.win.chooseApp(v => p.put({ value: v, name: p.win.apps.find(a => a.id === v)?.name ?? v }));
                    else if (pr.k === "folder") p.win.picker.show({ mode: "folder", title: "Choose a Folder", dir: Sys.folder("downloads"), done: r => p.put({ value: r[0] }) });
                    else if (pr.k === "focus") p.win.menu.popup([{ text: "Any", action: () => p.put({ value: "", name: "" }) }].concat((Os.prefs.focusModes ?? []).map(m => ({ text: m.name, icon: m.icon, action: () => p.put({ value: m.id, name: m.name }) })), [{ sep: true }, { text: "Turned off", action: () => p.put({ value: "off", name: "" }) }]));
                    else Os.job(pr.k === "net" ? ["nmcli", "-t", "-g", "NAME,TYPE", "connection", "show"] : ["bluetoothctl", "devices", "Paired"], (ok, out) => { const l = out.split("\n").filter(x => x); p.win.menu.popup([{ text: "Any", action: () => p.put({ value: "", name: "" }) }].concat(pr.k === "net" ? l.filter(x => /wireless|ethernet/.test(x)).map(x => x.replace(/:[^:]*$/, "").replace(/\\:/g, ":")).map(n => ({ text: n, action: () => p.put({ value: n, name: n }) })) : l.map(x => x.match(/^Device (\S+) (.*)$/)).filter(m => m).map(m => ({ text: m[2], action: () => p.put({ value: m[1], name: m[2] }) })))); });
                } }
        }
        Row { visible: !p.picking; spacing: 10; Txt { height: 28; text: "Run" } Btn { id: rb; readonly property var s: p.win.all.find(x => x.id === p.cur.sc); text: s?.name ?? "Choose…"; onClicked: p.win.menu.popup(p.win.all.map(x => ({ text: x.name, icon: x.icon, checked: x.id === p.cur.sc, action: () => p.put({ sc: x.id }) }))) } }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: sh.open = false } Btn { visible: !p.picking && !p.cur.id; text: "Back"; onClicked: p.picking = true } Btn { visible: !p.picking; text: "Done"; primary: true; onClicked: p.done() } }
    }
}
