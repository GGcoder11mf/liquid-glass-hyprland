import QtQuick
import Kit
import "."
// Passwords: everything the browser knows and more, behind the account's password (vault.h).
Frame {
    id: w
    width: 1000; height: 640; minimumWidth: 860; minimumHeight: 460
    title: "Passwords"
    side: v.locked ? 0 : 232
    property string sec: "all"
    property string pick: ""
    property bool editing: false
    property bool leakCheck: Os.setting("leakCheck", false) === true || Os.setting("leakCheck", false) === "true"
    readonly property var live: v.items.filter(i => !(i.deleted > 0))
    readonly property var bad: live.filter(i => i.leaked > 0 || i.reused > 0 || i.strength === 0)
    readonly property var secs: [
        { id: "all", name: "All", icon: "key", color: "#0a84ff", n: live.length },
        { id: "codes", name: "Codes", icon: "timer", color: "#ffb000", n: live.filter(i => i.otp).length },
        { id: "security", name: "Security", icon: "gpp_maybe", color: "#ff3b30", n: bad.length },
        { id: "deleted", name: "Deleted", icon: "delete", color: "#ff9500", n: v.items.length - live.length },
        { id: "wifi", name: "Wi-Fi", icon: "wifi", color: "#32ade6", n: v.networks.length }
    ]
    readonly property string find: q.text.trim().toLowerCase()
    readonly property var shown: {
        if (sec === "wifi") return v.networks.filter(n => n.name.toLowerCase().includes(find)).map(n => ({ id: "wifi:" + n.name, name: n.name, user: n.active ? "Connected" : "", wifi: true }));
        const l = sec === "deleted" ? v.items.filter(i => i.deleted > 0) : sec === "codes" ? live.filter(i => i.otp) : sec === "security" ? bad.slice().sort((a, b) => (b.leaked > 0) - (a.leaked > 0) || a.strength - b.strength) : live;
        return find ? l.filter(i => [i.name, i.user, i.host, i.notes ?? ""].join(" ").toLowerCase().includes(find)) : l;
    }
    readonly property var cur: shown.find(i => i.id === pick) ?? null
    function hue(s: string): color { let h = 0; for (const c of s) h = (h * 31 + c.charCodeAt(0)) % 360; return Qt.hsva(h / 360, 0.55, Theme.dark ? 0.78 : 0.74, 1); }
    function go(s: string): void { sec = s; editing = false; pick = ""; if (s === "wifi") v.wifi(); }
    function add(): void { if (v.locked) return; if (sec !== "all" && sec !== "codes") go("all"); pick = ""; editing = true; ed.start(null); }
    function problem(i: var): string { return i.leaked > 0 ? "Seen in a leak" : i.reused > 0 ? "Used " + (i.reused + 1) + " times" : i.strength === 0 ? "Easy to guess" : ""; }
    function tell(t: string): void { if (t) ask.show({ title: "Passwords", text: t, buttons: [{ text: "OK", primary: true, cancel: true }] }); }
    function copied(what: string): void { note.text = what + " copied"; toast.restart(); }
    function del(i: var): void { v.remove(i.id); pick = ""; editing = false; }
    function more(): void {
        menu.popup([{ text: "Import from a CSV file…", icon: "download", action: () => picker.show({ mode: "open", title: "Import Passwords", globs: ["*.csv"], dir: Sys.folder("downloads"), done: l => v.importCsv(l[0]) }) },
            { text: "Export as CSV…", icon: "upload", enabled: live.length > 0, action: () => ask.show({ title: "Export all passwords?", text: "The file is not protected: whoever opens it can read every password. Delete it when it has done its job.", buttons: [{ text: "Cancel", cancel: true }, { text: "Export…", primary: true, action: () => picker.show({ mode: "save", title: "Export Passwords", name: "Passwords.csv", done: l => { if (!v.exportCsv(l[0])) w.tell("The file could not be written."); } }) }] }) },
            { sep: true },
            { text: "Look for leaked passwords", icon: "travel_explore", checked: leakCheck, action: () => { if (leakCheck) { leakCheck = false; Os.setSetting("leakCheck", false); } else askLeaks(); } },
            { sep: true }, { text: "Lock Now", icon: "lock", action: () => v.lock() }]);
    }
    function askLeaks(): void { ask.show({ title: "Look for leaked passwords?", text: "Your passwords are compared with those known from data leaks by haveibeenpwned.com. Only the first 5 of 40 characters of each password’s fingerprint are sent, never a password, a name or a website.", buttons: [{ text: "Cancel", cancel: true }, { text: "Turn On", primary: true, action: () => { leakCheck = true; Os.setSetting("leakCheck", true); v.leaks(); } }] }); }
    property bool looked: false
    Vault {
        id: v
        onRefused: t => { why.text = t; pw.text = ""; shake.restart(); }
        onLockedChanged: { w.editing = false; w.pick = ""; q.text = ""; w.looked = false; if (locked) pw.input.forceActiveFocus(); else { pw.text = ""; why.text = ""; keys.forceActiveFocus(); v.wifi(); } }
        onItemsChanged: if (!locked && w.leakCheck && !w.looked && items.length) { w.looked = true; leaks(); }
        onSay: t => w.tell(t)
        onScanned: t => { if (w.editing) ed.code(t); }
    }
    // left alone for five minutes: locked
    Timer { interval: 300000; running: !v.locked && !w.active; onTriggered: if (!w.editing) v.lock() }
    Component.onCompleted: pw.input.forceActiveFocus()
    Item { id: keys; focus: true; Keys.onUpPressed: w.step(-1); Keys.onDownPressed: w.step(1); Keys.onDeletePressed: if (w.cur && !w.cur.wifi && !w.editing && w.sec !== "deleted") w.del(w.cur) }
    function step(d: int): void { const i = shown.findIndex(x => x.id === pick), n = shown[Math.max(0, Math.min(shown.length - 1, i + d))]; if (n) { editing = false; pick = n.id; list.positionViewAtIndex(shown.indexOf(n), ListView.Contain); } }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.add() }
    Shortcut { sequence: "Ctrl+F"; enabled: !v.locked; onActivated: q.input.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+L"; onActivated: v.lock() }
    Shortcut { sequence: "Ctrl+Shift+C"; enabled: !!w.cur?.pass; onActivated: { v.copy(w.cur.pass, true); w.copied("Password"); } }

    // ── locked ──
    Column {
        visible: v.locked; anchors.centerIn: parent; spacing: 12; width: 300
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 84; height: 84; radius: 21; gradient: Gradient { GradientStop { position: 0; color: "#5ac8fa" } GradientStop { position: 1; color: "#0a6cff" } } Sym { anchors.centerIn: parent; text: "key"; size: 48; fill: 1; color: "white"; rotation: -45 } }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Passwords Is Locked"; font.pixelSize: 20; font.weight: Font.Bold; font.family: Theme.display }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "Enter the password of your account."; color: Theme.text2 }
        Item {
            width: parent.width; height: 32
            Field { id: pw; property real dx: 0; x: dx; width: parent.width; height: 32; secret: true; placeholder: "Password"; enabled: !v.busy; onAccepted: if (text) { why.text = ""; v.unlock(text); } }
            IconBtn { anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; icon: v.busy ? "more_horiz" : "arrow_forward"; enabled: pw.text !== "" && !v.busy; onClicked: pw.accepted() }
            SequentialAnimation { id: shake; loops: 2; NumberAnimation { target: pw; property: "dx"; to: 9; duration: 60 } NumberAnimation { target: pw; property: "dx"; to: -9; duration: 90 } NumberAnimation { target: pw; property: "dx"; to: 0; duration: 60 } onFinished: pw.input.forceActiveFocus() }
        }
        Txt { id: why; width: parent.width; height: 16; horizontalAlignment: Text.AlignHCenter; color: Theme.red }
    }

    // ── what there is ──
    Item {
        visible: !v.locked; width: w.side; height: parent.height
        Flow {
            id: tiles
            x: 12; y: w.barH + 4; width: parent.width - 24; spacing: 8
            Repeater {
                model: w.secs.filter(s => s.id !== "wifi" || s.n > 0)
                Rectangle {
                    id: t
                    required property var modelData
                    readonly property bool on: w.sec === modelData.id
                    width: 100; height: 64; radius: 14; color: on ? modelData.color : tm.containsMouse ? Theme.fillHover : Theme.fill
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    scale: tm.pressed ? 0.96 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    Rectangle { x: 8; y: 8; width: 26; height: 26; radius: 13; color: t.on ? "white" : t.modelData.color; Sym { anchors.centerIn: parent; text: t.modelData.icon; size: 16; fill: 1; color: t.on ? t.modelData.color : "white" } }
                    Txt { anchors.right: parent.right; anchors.rightMargin: 11; y: 8; height: 26; text: t.modelData.n; font.pixelSize: 20; font.weight: Font.Bold; font.family: Theme.display; color: t.on ? "white" : Theme.text }
                    Txt { x: 11; y: 40; text: t.modelData.name; font.weight: Font.DemiBold; color: t.on ? "white" : Theme.text2 }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: w.go(t.modelData.id) }
                }
            }
        }
        Txt { x: 16; width: parent.width - 32; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; wrapMode: Text.Wrap; lineHeight: 1.15; font.pixelSize: Theme.sm; color: Theme.text2; text: v.checking ? "Looking for leaks…" : "Kept in the keyring of this computer. The browser fills them in." }
    }
    // ── the list ──
    Item {
        visible: !v.locked; x: w.side; width: 290; height: parent.height
        Field { id: q; x: 12; y: 10; width: parent.width - 86; icon: "search"; placeholder: "Search"; clearable: true; onEscaped: keys.forceActiveFocus(); onAccepted: w.step(1) }
        Row { anchors.right: parent.right; anchors.rightMargin: 6; y: 10; IconBtn { icon: "add"; tip: "New Password (Ctrl N)"; onClicked: w.add() } IconBtn { icon: "more_horiz"; tip: "More"; onClicked: w.more() } }
        ListView {
            id: list
            x: 8; y: w.barH; width: parent.width - 16; height: parent.height - y - 8; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            model: w.shown
            delegate: Hover {
                id: d
                required property var modelData
                width: list.width; height: 50; radius: 11; active: modelData.id === w.pick; activeColor: Theme.accent
                Rectangle { x: 8; width: 34; height: 34; radius: 9; anchors.verticalCenter: parent.verticalCenter; color: d.modelData.wifi ? "#32ade6" : w.hue(d.modelData.name); Txt { visible: !d.modelData.wifi; anchors.centerIn: parent; text: d.modelData.name.slice(0, 1).toUpperCase(); font.pixelSize: 17; font.weight: Font.Bold; color: "white" } Sym { visible: !!d.modelData.wifi; anchors.centerIn: parent; text: "wifi"; size: 20; color: "white" } }
                readonly property string warn: w.sec === "security" ? w.problem(modelData) : ""
                Txt { x: 52; y: d.warn || d.modelData.user ? 8 : 16; width: parent.width - x - 30; height: 17; text: d.modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight; color: d.active ? Theme.accentInk : Theme.text }
                Txt { x: 52; y: 26; width: parent.width - x - 30; height: 15; text: d.warn || (d.modelData.user ?? ""); font.pixelSize: 12; elide: Text.ElideRight; color: d.active ? Theme.accentInk : Theme.text2; opacity: d.active ? 0.85 : 1 }
                Sym { visible: w.sec !== "deleted" && !d.modelData.wifi && w.problem(d.modelData) !== ""; anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; text: "warning"; size: 16; fill: 1; color: d.active ? Theme.accentInk : d.modelData.leaked > 0 ? Theme.red : Theme.orange }
                onClicked: { w.editing = false; w.pick = modelData.id; keys.forceActiveFocus(); }
                onRightClicked: { if (modelData.wifi) return; w.editing = false; w.pick = modelData.id; const i = modelData;
                    w.menu.popup(i.deleted > 0 ? [{ text: "Put Back", icon: "undo", action: () => v.restore(i.id) }, { text: "Delete Now", icon: "delete_forever", action: () => v.erase(i.id) }]
                        : [{ text: "Copy User Name", icon: "person", enabled: !!i.user, action: () => { v.copy(i.user, false); w.copied("User name"); } }, { text: "Copy Password", icon: "key", shortcut: "Ctrl+Shift+C", enabled: !!i.pass, action: () => { v.copy(i.pass, true); w.copied("Password"); } }, { text: "Copy Code", icon: "timer", enabled: !!i.otp, action: () => { v.copy(v.code(i.otp).code ?? "", true); w.copied("Code"); } }, { text: "Open Website", icon: "open_in_new", enabled: !!i.origin, action: () => Os.open(i.origin) }, { sep: true }, { text: "Delete", icon: "delete", action: () => w.del(i) }]); }
            }
        }
        ScrollBar { flick: list }
        Txt { visible: w.shown.length === 0 && !v.busy; width: parent.width - 48; x: 24; y: 190; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.15; color: Theme.text2; text: w.find ? "Nothing found" : ({ all: "No passwords yet. Add one with +, or import them from another browser with ⋯.", codes: "No verification codes. Edit a password and scan the website’s QR code.", security: "No problems found.", deleted: "Nothing deleted in the last 30 days.", wifi: "No known networks." })[w.sec] }
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.separator }
    }
    PwDetail { visible: !v.locked && !w.editing; x: w.side + 291; width: parent.width - x; height: parent.height; win: w; vault: v; item: w.cur }
    PwEdit { id: ed; visible: !v.locked && w.editing; x: w.side + 291; width: parent.width - x; height: parent.height; win: w; vault: v; onDone: id => { w.editing = false; if (id) w.pick = id; keys.forceActiveFocus(); } }
    function edit(i: var): void { editing = true; ed.start(i); }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: toast.running ? 22 : 6; width: note.implicitWidth + 32; height: 32; radius: 16; color: Theme.dark ? "#3a3a3e" : "#ffffff"; border.width: 1; border.color: Theme.separator; z: 50
        opacity: toast.running ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Txt { id: note; anchors.centerIn: parent; font.weight: Font.Medium }
        Timer { id: toast; interval: 1600 }
    }
}
