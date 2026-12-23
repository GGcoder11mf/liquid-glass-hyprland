import QtQuick
import Kit
// One action in the editor: a badge and a sentence with its values in it
Item {
    id: s
    property var ed
    property string u: ""                    // key of the step
    property int n: 0                        // its place
    property bool ghost: false
    readonly property var step: { ed.rev; return ed.steps[u] ?? ({ t: "note" }); }
    readonly property var def: ed.win.kinds[step.t] ?? ({ name: "Unknown action", say: "Unknown action: " + step.t, icon: "help", color: "#8e8e93", p: [] })
    readonly property int deep: ed.depths[n] ?? 0
    readonly property var long_: def.p.find(p => p.type === "long") ?? null
    readonly property string state_: ed.runAt === n ? ed.runState : ""
    // "Set the volume to {n} %" → words and values
    readonly property var parts: { const o = []; for (const x of def.say.split(/(\{\w+\})/)) { const m = x.match(/^\{(\w+)\}$/); if (m) o.push({ p: def.p.find(p => p.k === m[1]) }); else for (const y of x.trim().split(/\s+/)) if (y) o.push({ w: y }); } return o; }
    readonly property bool needsB: !(step.t === "if" && ["empty", "any"].includes(step.op ?? "has"))
    implicitHeight: box.height
    Rectangle { visible: s.deep > 0; x: s.deep * 22 - 12; width: 2; height: parent.height + 8; radius: 1; color: Theme.separator }
    Rectangle {
        id: box
        x: s.deep * 22; width: parent.width - x; height: Math.max(44, fl.implicitHeight + 18) + (lg.visible ? lg.height + 10 : 0) + (tail.visible ? tail.implicitHeight + 6 : 0); radius: 14
        color: s.ghost ? Theme.sheet : Theme.dark ? Qt.rgba(1, 1, 1, hh.hovered ? 0.105 : 0.075) : Qt.rgba(1, 1, 1, hh.hovered ? 0.75 : 0.6)
        border.width: s.state_ ? 2 : 1; border.color: s.state_ === "bad" ? Theme.red : s.state_ === "run" ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)
        Behavior on height { enabled: !s.ghost; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        HoverHandler { id: hh }
        MouseArea {
            anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; preventStealing: true; property real py: 0
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onPressed: m => { py = m.y; s.ed.leave(); }
            onPositionChanged: m => { if (pressedButtons & Qt.LeftButton && (s.ed.held !== "" || Math.abs(m.y - py) > 5)) s.ed.lift(s, py, mapToItem(s.ed.stage, m.x, m.y)); }
            onReleased: s.ed.drop()
            onCanceled: s.ed.put()
            onClicked: m => { if (m.button === Qt.RightButton) s.ed.stepMenu(s.u); }
        }
        Rectangle { x: 10; y: 9; width: 26; height: 26; radius: 7; color: s.def.color; Sym { anchors.centerIn: parent; text: s.def.icon; size: 17; fill: 1; color: "white" } }
        Flow {
            id: fl
            x: 46; y: 10; width: parent.width - 46 - 34; spacing: 5
            Repeater {
                model: s.parts
                Item {
                    required property var modelData
                    readonly property bool off: modelData.p?.k === "b" && !s.needsB
                    visible: !off
                    implicitWidth: ld.item?.implicitWidth ?? 0; implicitHeight: 24
                    Loader {
                        id: ld
                        sourceComponent: parent.modelData.p ? cP : cW
                        Component { id: cW; Txt { height: 24; text: modelData.w; font.weight: s.def.p.length === 0 || s.long_ ? Font.DemiBold : Font.Normal } }
                        Component { id: cP; ScParam { ed: s.ed; def: modelData.p; value: s.step[modelData.p.k] ?? modelData.p.def; onGave: v => s.ed.change(s.u, modelData.p.k, v) } }
                    }
                }
            }
        }
        Rectangle {
            id: lg
            visible: s.long_ !== null; x: 46; y: Math.max(44, fl.implicitHeight + 18) - 4; width: parent.width - 60; height: Math.max(34, Math.min(220, te.implicitHeight + 16)); radius: 9; clip: true
            color: te.activeFocus ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : "white") : Theme.fill; border.width: te.activeFocus ? 1.5 : 0; border.color: Theme.accent
            Flickable {
                id: tf
                anchors.fill: parent; anchors.margins: 8; contentHeight: te.implicitHeight; boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height
                TextEdit {
                    id: te
                    width: tf.width; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text; selectionColor: Theme.accent; font.family: s.step.t === "sh" ? Theme.mono : Theme.font; font.pixelSize: s.step.t === "sh" ? 12 : 13; renderType: Text.NativeRendering
                    text: s.long_ ? s.step[s.long_.k] ?? s.long_.def : ""
                    onTextChanged: if (activeFocus && s.long_) s.ed.change(s.u, s.long_.k, text)
                    onCursorRectangleChanged: { if (cursorRectangle.y < tf.contentY) tf.contentY = cursorRectangle.y; else if (cursorRectangle.y + cursorRectangle.height > tf.contentY + tf.height) tf.contentY = cursorRectangle.y + cursorRectangle.height - tf.height; }
                    Keys.onEscapePressed: s.ed.leave()
                    HoverHandler { cursorShape: Qt.IBeamCursor }
                    Txt { visible: te.text === ""; text: ({ text: "Write something. {Result} is what the last action gave", sh: "echo \"$1\"", note: "A comment for yourself" })[s.step.t] ?? ""; color: Theme.text3; font: te.font }
                }
            }
        }
        Txt { id: tail; visible: text !== ""; x: 46; width: parent.width - 60; anchors.bottom: parent.bottom; anchors.bottomMargin: 9; wrapMode: Text.Wrap; font.pixelSize: 12; color: s.state_ === "bad" ? Theme.red : Theme.text2; text: s.state_ === "bad" ? s.ed.runNote : s.def.note ?? "" }
        IconBtn { visible: hh.hovered && s.step.t !== "end" && !s.ghost; anchors.right: parent.right; anchors.rightMargin: 6; y: 8; icon: "close"; size: 16; ink: Theme.text2; tip: "Remove"; onClicked: s.ed.remove(s.u, false) }
    }
}
