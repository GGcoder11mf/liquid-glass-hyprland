import QtQuick
import Kit
// One password: what it is for, everything to copy, and what is wrong with it.
Flickable {
    id: p
    required property var win
    required property var vault
    property var item: null
    readonly property var i: item ?? ({})
    property bool open: false                 // the password is readable
    property string psk: ""
    onItemChanged: if ((item?.id ?? "") !== last) { last = item?.id ?? ""; open = false; psk = ""; past = false; }
    property string last: ""
    property bool past: false
    contentHeight: col.height + 90; clip: true; boundsBehavior: Flickable.StopAtBounds
    function dots(s: string): string { return "•".repeat(Math.min(16, Math.max(8, s.length))); }
    function when(ms: real): string { return ms > 0 ? Qt.formatDate(new Date(ms), "d MMMM yyyy") : ""; }
    component Line: Item {
        id: l
        property string label; property string value; property bool secret: false; property bool mono: false; property bool link: false; property string what: label
        default property alias tail: tl.data
        width: parent?.width ?? 0; height: Math.max(42, vt.implicitHeight + 22)
        Rectangle { visible: l.y > 0; x: 14; width: parent.width - 28; height: 1; color: Theme.separator }
        Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 9; color: Theme.fill; opacity: lh.hovered && l.value ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
        HoverHandler { id: lh }
        TapHandler { enabled: l.value !== ""; onTapped: { if (l.link) { Os.open(p.i.origin); return; } p.vault.copy(l.value, l.secret); p.win.copied(l.what); } }
        Txt { x: 14; y: 13; text: l.label; color: Theme.text2 }
        Txt { id: vt; x: 130; y: 13; width: parent.width - 144 - tl.width; horizontalAlignment: Text.AlignRight; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText; text: l.secret && !p.open ? p.dots(l.value) : l.value || "—"; font.family: l.mono && (p.open || !l.secret) ? Theme.mono : Theme.font; color: l.link ? Theme.accent : Theme.text }
        Row { id: tl; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter }
    }
    component Box: Rectangle { default property alias c: bc.data; width: parent.width; height: bc.height; radius: 14; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(1, 1, 1, 0.6); border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06); Column { id: bc; width: parent.width } }
    Column { visible: !p.item; anchors.horizontalCenter: parent.horizontalCenter; y: p.height / 2 - 60; spacing: 8; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "key"; size: 52; color: Theme.text3 } Txt { text: "No password selected"; color: Theme.text2 } }
    Column {
        id: col
        visible: !!p.item; x: 24; y: 60; width: p.width - 48; spacing: 16
        Row {
            spacing: 14; width: parent.width
            Rectangle { width: 60; height: 60; radius: 15; color: p.i.wifi ? "#32ade6" : p.win.hue(p.i.name ?? ""); Txt { visible: !p.i.wifi; anchors.centerIn: parent; text: (p.i.name ?? "").slice(0, 1).toUpperCase(); font.pixelSize: 30; font.weight: Font.Bold; color: "white" } Sym { visible: !!p.i.wifi; anchors.centerIn: parent; text: "wifi"; size: 34; color: "white" } }
            Column { width: parent.width - 74; anchors.verticalCenter: parent.verticalCenter; spacing: 3; Txt { width: parent.width; elide: Text.ElideRight; text: p.i.name ?? ""; font.pixelSize: 22; font.weight: Font.Bold; font.family: Theme.display } Txt { width: parent.width; elide: Text.ElideRight; color: Theme.text2; text: p.i.deleted > 0 ? "Deleted for good in " + Math.max(1, 30 - Math.floor((Date.now() - p.i.deleted) / 864e5)) + " days" : p.i.wifi ? p.i.user || "Known network" : p.i.modified > 0 ? "Changed " + p.when(p.i.modified) : p.i.host || "Saved by the browser" } }
        }
        // what is wrong
        Repeater {
            model: p.i.wifi || p.i.deleted > 0 || !p.item ? [] : [p.i.leaked > 0 ? ["This password was seen in a data leak " + p.i.leaked.toLocaleString(Qt.locale(), "f", 0) + (p.i.leaked === 1 ? " time." : " times."), "Whoever has the list tries it everywhere. Change it on the website.", Theme.red] : null, p.i.reused > 0 ? ["Also used for " + p.win.live.filter(o => o.pass === p.i.pass && o.id !== p.i.id).map(o => o.name).slice(0, 4).join(", "), "If one of them leaks, all of them are open.", Theme.orange] : null, p.i.strength === 0 && !(p.i.leaked > 0) ? ["This password is easy to guess", "A longer one from this app is safer, and you never have to type it.", Theme.orange] : null].filter(x => x)
            Rectangle {
                required property var modelData
                width: col.width; height: wc.height + 22; radius: 14; color: Qt.alpha(modelData[2], 0.14); border.width: 1; border.color: Qt.alpha(modelData[2], 0.3)
                Sym { x: 13; y: 11; text: "warning"; size: 20; fill: 1; color: parent.modelData[2] }
                Column { id: wc; x: 44; y: 11; width: parent.width - 58; spacing: 2; Txt { width: parent.width; wrapMode: Text.Wrap; text: modelData[0]; font.weight: Font.DemiBold } Txt { width: parent.width; wrapMode: Text.Wrap; text: modelData[1]; color: Theme.text2; font.pixelSize: 12 } }
            }
        }
        Box {
            visible: !p.i.wifi
            Line { label: "User Name"; value: p.i.user ?? "" }
            Line { label: "Password"; value: p.i.pass ?? ""; secret: true; mono: true; IconBtn { visible: !!p.i.pass; icon: p.open ? "visibility_off" : "visibility"; size: 18; tip: p.open ? "Hide" : "Show"; onClicked: p.open = !p.open } }
            Loader {
                active: !!p.i.otp && p.visible; visible: active; width: parent.width; height: active ? 42 : 0
                sourceComponent: Line {
                    id: cl
                    property var c: p.vault.code(p.i.otp)
                    label: "Code"; what: "Code"; value: c.code ?? ""; mono: true
                    Timer { interval: 250; running: true; repeat: true; onTriggered: cl.c = p.vault.code(p.i.otp) }
                    Item { width: 30; height: 28; Canvas { id: cv; anchors.centerIn: parent; width: 20; height: 20; readonly property real f: (cl.c.left ?? 0) / (cl.c.period ?? 30); onFChanged: requestPaint(); onPaint: { const x = getContext("2d"); x.reset(); x.lineWidth = 2.6; x.strokeStyle = Theme.separator; x.beginPath(); x.arc(10, 10, 8, 0, 7); x.stroke(); x.strokeStyle = (cl.c.left ?? 0) < 6 ? Theme.red : Theme.accent; x.beginPath(); x.arc(10, 10, 8, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f); x.stroke(); } } }
                }
            }
            Line { visible: !!p.i.origin; label: "Website"; value: p.i.host ?? ""; link: true }
        }
        Box { visible: !!p.i.wifi; Line { label: "Password"; value: p.psk; secret: true; mono: true; Btn { visible: p.psk === ""; text: "Show"; onClicked: { const id = p.item.id; p.vault.wifiPassword(p.item.name, s => { if (p.item?.id !== id) return; p.psk = s; p.open = true; if (!s) p.win.tell("This network has no password, or you are not allowed to see it."); }); } } IconBtn { visible: p.psk !== ""; icon: p.open ? "visibility_off" : "visibility"; size: 18; onClicked: p.open = !p.open } } }
        Box { visible: !!p.i.notes; Txt { x: 14; topPadding: 11; bottomPadding: 12; width: parent.width - 28; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: p.i.notes ?? ""; lineHeight: 1.15 } }
        Box {
            visible: (p.i.history?.length ?? 0) > 0
            Hover { width: parent.width; height: 40; radius: 14; Txt { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "Earlier Passwords"; color: Theme.text2 } Sym { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "chevron_right"; size: 18; color: Theme.text2; rotation: p.past ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Theme.med } } } onClicked: p.past = !p.past }
            Repeater { model: p.past ? p.i.history : []; Line { required property var modelData; label: "until " + Qt.formatDate(new Date(modelData.until), "d MMM yyyy"); value: modelData.pass; secret: true; mono: true; what: "Password" } }
        }
        Row {
            visible: !p.i.wifi; spacing: 8
            Btn { visible: !(p.i.deleted > 0); text: "Edit"; onClicked: p.win.edit(p.item) }
            Btn { visible: !(p.i.deleted > 0) && !!p.i.origin && p.win.problem(p.i) !== ""; text: "Change on Website"; primary: true; onClicked: Os.open(p.i.origin + "/.well-known/change-password") }
            Btn { visible: !(p.i.deleted > 0); text: "Delete"; danger: true; onClicked: p.win.del(p.item) }
            Btn { visible: p.i.deleted > 0; text: "Put Back"; primary: true; onClicked: p.vault.restore(p.i.id) }
            Btn { visible: p.i.deleted > 0; text: "Delete Now"; danger: true; onClicked: p.vault.erase(p.i.id) }
        }
    }
}
