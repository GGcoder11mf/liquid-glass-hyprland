import QtQuick
import Kit
import "."
// A question a shortcut asks: rice-suite ask '{ kind: text | list | alert | show, title, value, list, name, icon, color }' → prints { v } or ends with 1
AppWindow {
    id: w
    readonly property var o: { try { return JSON.parse(Sys.args[0] ?? "{}"); } catch (e) { return {}; } }
    title: o.name ?? "Shortcuts"; visible: false
    readonly property bool long_: o.kind === "show" && (o.title ?? "").length > 160
    width: long_ ? 560 : 400
    minimumWidth: 300; minimumHeight: 100
    // as large as what it says, then fixed: so it floats in the middle
    function fit(): void { const up = who.implicitHeight + 4 + Math.min(360, tt.implicitHeight), h = o.kind === "list" ? up + 84 + Math.min(10, (o.list ?? []).length) * 34 : Math.min(520, Math.max(130, up + (o.kind === "text" ? 122 : 84))); minimumWidth = maximumWidth = width; height = h; minimumHeight = maximumHeight = h; visible = true; }
    property int at: 0
    function yes(): void { Sys.answer(JSON.stringify({ v: o.kind === "text" ? f.text : o.kind === "list" ? String(o.list[at] ?? "") : "ok" })); }
    function no(): void { Sys.answer(""); }
    onClosing: no()
    Shortcut { sequence: "Escape"; onActivated: w.no() }
    Shortcut { sequences: ["Return", "Enter"]; onActivated: w.yes() }
    Component.onCompleted: { fit(); if (o.kind === "text") { f.input.forceActiveFocus(); f.input.selectAll(); } else keys.forceActiveFocus(); }
    Glass { anchors.fill: parent }
    MouseArea { anchors.fill: parent; onPressed: w.startSystemMove() }
    Rectangle { x: 18; y: 18; width: 40; height: 40; radius: 10; color: w.o.color ?? Theme.accent; Sym { anchors.centerIn: parent; text: w.o.icon ?? "bolt"; size: 25; fill: 1; color: "white" } }
    Item {
        id: keys
        Keys.onUpPressed: { w.at = Math.max(0, w.at - 1); l.positionViewAtIndex(w.at, ListView.Contain); }
        Keys.onDownPressed: { w.at = Math.min((w.o.list ?? []).length - 1, w.at + 1); l.positionViewAtIndex(w.at, ListView.Contain); }
    }
    Column {
        id: head
        x: 72; y: 18; width: w.width - 92; spacing: 4
        Txt { id: who; width: parent.width; text: w.o.name ?? ""; color: Theme.text2; font.pixelSize: 12 }
        Flickable {
            width: parent.width; height: Math.min(360, tt.implicitHeight); contentHeight: tt.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            TextEdit { id: tt; width: parent.width; readOnly: true; selectByMouse: w.o.kind === "show"; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; text: w.o.title || (w.o.kind === "show" ? "Nothing" : ""); color: Theme.text; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: w.long_ ? 13 : 15; font.weight: w.long_ ? Font.Normal : Font.DemiBold }
        }
    }
    Field { id: f; visible: w.o.kind === "text"; x: 72; y: head.y + head.height + 12; width: parent.width - 90; text: w.o.value ?? ""; onAccepted: w.yes(); onEscaped: w.no() }
    ListView {
        id: l
        visible: w.o.kind === "list"; x: 12; y: head.y + head.height + 12; width: parent.width - 24; height: parent.height - y - 54; clip: true; boundsBehavior: Flickable.StopAtBounds
        model: w.o.kind === "list" ? w.o.list : []
        delegate: Hover { required property string modelData; required property int index; width: l.width; height: 34; radius: 10; active: index === w.at; activeColor: Theme.accent; onClicked: w.at = index; mouse.onDoubleClicked: { w.at = index; w.yes(); } Txt { x: 12; width: parent.width - 24; height: 34; text: parent.modelData; color: parent.active ? Theme.accentInk : Theme.text } }
    }
    ScrollBar { visible: l.visible; flick: l }
    Row {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 16; spacing: 8
        Btn { visible: w.o.kind === "show" && !!w.o.title; text: "Copy"; onClicked: { Os.copyText(w.o.title); w.yes(); } }
        Btn { visible: w.o.kind !== "show"; text: "Cancel"; onClicked: w.no() }
        Btn { text: w.o.kind === "list" ? "Choose" : w.o.kind === "alert" ? "Continue" : w.o.kind === "text" ? "OK" : "Done"; primary: true; onClicked: w.yes() }
    }
}
