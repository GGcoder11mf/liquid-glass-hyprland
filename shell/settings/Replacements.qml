import QtQuick
import qs.services
import qs.widgets

// Text replacement: what is typed, and what it becomes (services/Typer.qml, plugins/liquidglass/typing.hpp)
Group {
    id: g
    title: "Text Replacement"
    footer: "Type the short form, then a space or a full stop. Works in apps that use the system's text fields; never in passwords."
    // an empty row at the end is the one for a new entry
    property bool adding: false
    // changed in one step: a row that is being typed in must not be made anew
    property int rows: Prefs.replacements.length
    property bool busy: false
    readonly property int due: Prefs.replacements.length + (adding ? 1 : 0)
    onDueChanged: if (!busy) rows = due
    function change(i: int, side: string, text: string): void {
        const l = Prefs.replacements.map(r => ({ from: r.from, to: r.to }));
        if (i >= l.length) l.push({ from: "", to: "" });
        l[i][side] = side === "from" ? text.trim() : text;
        busy = true;
        adding = false;
        Prefs.replacements = l.filter(r => r.from || r.to);
        busy = false;
        rows = due;
    }
    SToggle { label: "Replace text while typing"; key: "replaceText" }
    Repeater {
        model: g.rows
        Item {
            id: row
            required property int index
            readonly property var r: Prefs.replacements[index] ?? { from: "", to: "" }
            width: g.width; height: 38
            enabled: Prefs.replaceText; opacity: enabled ? 1 : 0.45
            Rectangle { x: 10; width: parent.width - 20; height: 1; color: Theme.separator }
            SField { id: from; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 110; value: row.r.from; placeholder: "omw"; next: to.input; onEdited: t => g.change(row.index, "from", t); Component.onCompleted: if (row.index >= Prefs.replacements.length) input.forceActiveFocus() }
            Sym { anchors.left: from.right; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: "arrow_forward"; size: 16; color: Theme.text3 }
            SField { id: to; anchors.left: from.right; anchors.leftMargin: 32; anchors.right: del.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; value: row.r.to; placeholder: "On my way!"; onEdited: t => g.change(row.index, "to", t) }
            Sym {
                id: del
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                text: "do_not_disturb_on"; size: 18; fill: 1; color: dm.containsMouse ? Theme.red : Theme.text3
                MouseArea { id: dm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (row.index >= Prefs.replacements.length) g.adding = false; else Prefs.replacements = Prefs.replacements.filter((x, i) => i !== row.index); } }
            }
        }
    }
    SRow { label: ""; enabled: Prefs.replaceText; SButton { text: "Add"; onClicked: { g.adding = false; g.adding = true; } } }
}
