import QtQuick
import Kit
Flickable {
    id: e
    required property var win
    required property var vault
    signal done(string id)
    property var old: null
    property string otp: ""
    contentHeight: col.height + 90; clip: true; boundsBehavior: Flickable.StopAtBounds
    function start(i: var): void { old = i; ti.text = i ? (i.title || "") : ""; si.text = i?.origin ? i.origin.replace(/^https:\/\//, "") : ""; us.text = i?.user ?? ""; pa.text = i?.pass ?? ""; no.text = i?.notes ?? ""; otp = i?.otp ?? ""; oc.text = ""; contentY = 0; (i ? pa : si).input.forceActiveFocus(); if (!i) pa.text = vault.generate(0); }
    function code(t: string): void { const c = vault.cleanOtp(t); if (c) { otp = c; oc.text = ""; } else win.tell("This is not a setup key. Websites show it as a QR code, or as letters and digits when you choose “can’t scan”."); }
    readonly property string origin: { const s = si.text.trim(); return /^(https?:\/\/)?[^\s\/]+(\.[^\s\/.]+)+([\/:].*)?$/.test(s) || /^(https?:\/\/)?localhost/.test(s) ? s : ""; }
    readonly property bool ready: (origin !== "" || (si.text.trim() === "" && ti.text.trim() !== "")) && (pa.text !== "" || otp !== "")
    function save(): void {
        if (!ready) return;
        if (oc.text.trim()) { code(oc.text); if (oc.text.trim()) return; }
        const o = origin ? origin.replace(/^(https?:\/\/)?/, m => m || "https://").replace(/^(https?:\/\/[^\/]+).*/, "$1").toLowerCase() : "", twin = vault.items.find(x => !(x.deleted > 0) && o && x.origin === o && x.user === us.text.trim() && x.id !== old?.id);
        const go = id => done(vault.save({ id: id, title: ti.text.trim(), site: origin, user: us.text.trim(), pass: pa.text, notes: no.text.trim(), otp: otp }));
        if (twin) win.ask.show({ title: "There already is a password for this account", text: twin.name + ", " + (twin.user || "no user name"), buttons: [{ text: "Cancel", cancel: true }, { text: "Replace It", primary: true, action: () => { if (old) vault.erase(old.id); go(twin.id); } }] });
        else go(old?.id ?? "");
    }
    Keys.onEscapePressed: done("")
    Shortcut { sequence: "Ctrl+S"; enabled: e.visible; onActivated: e.save() }
    component Lab: Txt { color: Theme.text2; font.pixelSize: 12; topPadding: 4 }
    Column {
        id: col
        x: 24; y: 56; width: e.width - 48; spacing: 6
        Txt { text: e.old ? "Edit Password" : "New Password"; font.pixelSize: 22; font.weight: Font.Bold; font.family: Theme.display; bottomPadding: 6 }
        Lab { text: "Website" }
        Field { id: si; width: parent.width; placeholder: "example.com"; onAccepted: us.input.forceActiveFocus(); onEscaped: e.done("") }
        Txt { visible: si.text.trim() !== "" && e.origin === ""; text: "This is not a web address. Leave it empty and give a name instead."; color: Theme.orange; font.pixelSize: 11; width: parent.width; wrapMode: Text.Wrap }
        Lab { text: "Name" }
        Field { id: ti; width: parent.width; placeholder: e.origin ? "From the website" : "What is it for?"; onAccepted: us.input.forceActiveFocus(); onEscaped: e.done("") }
        Lab { text: "User Name" }
        Field { id: us; width: parent.width; placeholder: "Email or user name"; onAccepted: pa.input.forceActiveFocus(); onEscaped: e.done("") }
        Lab { text: "Password" }
        Item {
            width: parent.width; height: 28
            Field { id: pa; width: parent.width - 112; input.font.family: Theme.mono; onAccepted: e.save(); onEscaped: e.done("") }
            Btn { anchors.right: parent.right; width: 104; text: "New Strong"; onClicked: e.win.menu.popup([{ text: "Easy to Type", icon: "keyboard", action: () => pa.text = e.vault.generate(0) }, { text: "Letters and Digits Only", icon: "abc", action: () => pa.text = e.vault.generate(1) }, { text: "With Special Characters", icon: "asterisk", action: () => pa.text = e.vault.generate(2) }]) }
        }
        Row {
            spacing: 8; height: 16; visible: pa.text !== ""
            readonly property int s: e.vault.strength(pa.text)
            Repeater { model: 3; Rectangle { required property int index; width: 34; height: 4; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: index <= parent.s ? [Theme.red, Theme.orange, Theme.green][parent.s] : Theme.fill } }
            Txt { text: ["Easy to guess", "Fair", "Strong"][parent.s]; font.pixelSize: 11; color: Theme.text2 }
        }
        Lab { text: "Verification Code" }
        Item {
            width: parent.width; height: 28
            Field { id: oc; visible: e.otp === ""; width: parent.width - 112; placeholder: "Setup key from the website"; onAccepted: if (text.trim()) e.code(text); onEscaped: e.done("") }
            Btn { visible: e.otp === ""; anchors.right: parent.right; width: 104; text: "Scan Screen"; enabled: !e.vault.busy; onClicked: e.vault.scan() }
            Row { visible: e.otp !== ""; spacing: 8; Sym { text: "check_circle"; fill: 1; size: 18; color: Theme.green; anchors.verticalCenter: parent.verticalCenter } Txt { text: "Set up"; anchors.verticalCenter: parent.verticalCenter } Btn { text: "Remove"; onClicked: e.otp = "" } }
        }
        Lab { text: "Notes" }
        Rectangle {
            width: parent.width; height: Math.max(72, no.implicitHeight + 18); radius: 12; color: no.activeFocus ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.85)) : Theme.fill; border.width: no.activeFocus ? 2 : 0; border.color: Qt.alpha(Theme.accent, 0.65)
            TextEdit { id: no; anchors { fill: parent; margins: 9; leftMargin: 12; rightMargin: 12 } wrapMode: TextEdit.Wrap; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.md; selectionColor: Theme.accent; selectByMouse: true; textFormat: TextEdit.PlainText; Keys.onEscapePressed: e.done(""); KeyNavigation.tab: sv }
        }
        Item { width: 1; height: 6 }
        Row { spacing: 8; Btn { id: sv; text: "Save"; primary: true; enabled: e.ready; onClicked: e.save() } Btn { text: "Cancel"; onClicked: e.done("") } }
    }
}
