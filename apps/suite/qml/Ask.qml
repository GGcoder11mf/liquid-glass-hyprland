import QtQuick
import Kit
// ask.show({ title, text, icon, field, placeholder, buttons: [{ text, primary, danger, action(fieldText) }] }); Esc = last button's cancel
Sheet {
    id: s
    property var d: ({})
    property bool answered: false
    w: 380
    property var prev: null
    onOpenChanged: if (!open && prev) { prev.forceActiveFocus(); prev = null; }
    Shortcut { sequences: ["Return", "Enter"]; enabled: s.open; onActivated: s.hit((s.d.buttons ?? []).find(b => b.primary)) }
    Shortcut { sequence: "Escape"; enabled: s.open; onActivated: s.cancel() }
    function show(o) { if (!open) prev = s.Window.activeFocusItem; d = o; answered = false; f.text = o.field ?? ""; open = true; if (o.field !== undefined) { f.input.forceActiveFocus(); f.input.selectAll(); } else keys.forceActiveFocus(); }
    function hit(b) { answered = true; const v = f.text; open = false; if (b && b.action) b.action(v); }
    function cancel() { hit((d.buttons ?? []).find(b => b.cancel)); }
    onDismissed: if (!answered) { answered = true; const b = (d.buttons ?? []).find(b => b.cancel); if (b && b.action) b.action(""); }
    title: d.title ?? ""
    Txt { visible: !!s.d.text; width: parent.width; text: s.d.text ?? ""; wrapMode: Text.Wrap; color: Theme.text2; lineHeight: 1.15; maximumLineCount: 12 }
    Field { id: f; visible: s.d.field !== undefined; width: parent.width; placeholder: s.d.placeholder ?? ""; onAccepted: s.hit((s.d.buttons ?? []).find(b => b.primary)); onEscaped: s.cancel() }
    Item {
        id: keys
        width: parent.width; height: 32
        Row {
            anchors.right: parent.right; anchors.bottom: parent.bottom; spacing: 8
            Repeater { model: s.d.buttons ?? []; Btn { required property var modelData; text: modelData.text; primary: !!modelData.primary; danger: !!modelData.danger; onClicked: s.hit(modelData) } }
        }
    }
}
