import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets

// Look Up (⌃⌘D): what the selected word means, beside the pointer. Another word can be typed into the field; the words
// "similar" to it can be clicked. ⎋ closes.
GlassHost {
    id: win
    name: "lookup"; uid: 47
    radius: 20
    readonly property bool open: Shell.overlay === "lookup"
    readonly property var entry: Words.panel.entry
    readonly property var groups: entry?.groups ?? []
    property bool placed: false
    property point spot
    shown: open && placed
    readonly property int boxW: 380
    readonly property real boxH: Math.min(440, 52 + Math.max(64, body.height) + 46)
    want: Qt.rect(Math.max(10, Math.min((screen?.width ?? 1920) - boxW - 10, spot.x - 40)), up ? spot.y - boxH - 14 : spot.y + 18, boxW, boxH)
    origin: Math.max(0, Math.min(1, (spot.x - want.x) / boxW))
    onOpenChanged: if (open) { if (Shell.lookWord) { field.text = Shell.lookWord; Words.panel.look(Shell.lookWord); } flick.contentY = 0; pick.running = true; } else { placed = false; Shell.lookWord = ""; }
    Process {
        id: pick
        // where the pointer is, and what is selected
        command: ["sh", "-c", "hyprctl cursorpos; timeout 1 wl-paste -p -n -t text 2>/dev/null | head -c 300"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!win.open) return;
                const i = text.indexOf("\n"), p = text.slice(0, i).split(",").map(Number), H = win.screen?.height ?? 1080, W = win.screen?.width ?? 1920;
                if (Shell.lookWord) win.spot = Qt.point(W / 2 - win.boxW / 2 + 40, Math.round(H * 0.24));
                else {
                    win.spot = Qt.point(p[0] - (win.screen?.x ?? 0), p[1] - (win.screen?.y ?? 0));
                    const s = text.slice(i + 1).trim().split("\n")[0].replace(/^[\s"'“”‘’(\[.,;:!?]+|[\s"'“”‘’)\].,;:!?]+$/g, "");
                    field.text = s.length <= 60 ? s : "";
                    Words.panel.look(field.text);
                }
                win.up = win.spot.y > H * 0.55;
                win.placed = true;
                field.selectAll();
            }
        }
    }
    Timer { id: typed; interval: 160; onTriggered: { flick.contentY = 0; Words.panel.look(field.text); } }

    Rectangle {
        x: 12; y: 12; width: parent.width - 24 - 38; height: 30; radius: 15
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
        Sym { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "menu_book"; size: 17; color: Theme.text2 }
        TextInput {
            id: field
            x: 34; width: parent.width - 46; anchors.verticalCenter: parent.verticalCenter
            focus: true; clip: true
            font.family: Theme.font; font.pixelSize: Theme.textMd; color: Theme.text; selectionColor: Qt.alpha(Theme.accent, 0.5); selectedTextColor: Theme.text
            onTextEdited: typed.restart()
            Txt { anchors.fill: parent; visible: field.text === ""; text: "Look up a word"; color: Theme.text3 }
            Keys.onEscapePressed: Shell.closeAll()
            Keys.onDownPressed: flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY + 60)
            Keys.onUpPressed: flick.contentY = Math.max(0, flick.contentY - 60)
        }
    }
    component Round: Item {
        id: rb
        property string sym
        property bool on: false
        signal tapped
        width: 30; height: 30
        ControlGlass { knobR_: Qt.rect(0, 0, 30, 30); radius: 15; color: rb.on ? Theme.accent : Theme.fill; glow: rm.containsMouse ? 0.7 : 0; at: Qt.point(rm.mouseX, rm.mouseY) }
        Sym { anchors.centerIn: parent; text: rb.sym; size: 17; fill: 1; color: rb.on ? Theme.accentInk : Theme.text }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.tapped() }
    }
    Round { x: parent.width - 42; y: 12; sym: Words.speaking ? "stop" : "volume_up"; on: Words.speaking; onTapped: Words.say(win.groups[0]?.word ?? field.text) }

    Flickable {
        id: flick
        x: 0; y: 50; width: parent.width; height: parent.height - 50 - 44
        contentHeight: body.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            x: 18; width: flick.width - 36; topPadding: 4; bottomPadding: 8; spacing: 6
            Txt { visible: win.groups.length > 0; width: parent.width; text: win.entry?.word ?? ""; font.family: Theme.display; font.pixelSize: 24; font.weight: Font.Bold }
            Repeater {
                model: win.groups
                Column {
                    id: g
                    required property var modelData
                    width: body.width; spacing: 5; bottomPadding: 6
                    Txt { text: g.modelData.pos + (g.modelData.word !== win.entry.word ? "  ·  " + g.modelData.word : ""); font.weight: Font.DemiBold; font.italic: true; color: Theme.text2 }
                    Repeater {
                        model: g.modelData.senses.slice(0, 5)
                        Item {
                            id: s
                            required property var modelData
                            required property int index
                            width: g.width; height: sc.height
                            Txt { text: s.index + 1; color: Theme.text3; font.weight: Font.DemiBold; visible: g.modelData.senses.length > 1 }
                            Column {
                                id: sc
                                x: g.modelData.senses.length > 1 ? 18 : 0; width: parent.width - x; spacing: 2
                                Txt { width: parent.width; wrapMode: Text.Wrap; text: s.modelData.text; textFormat: Text.PlainText }
                                Txt { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; text: s.modelData.examples[0] ? "“" + s.modelData.examples[0] + "”" : ""; textFormat: Text.PlainText; font.italic: true; color: Theme.text2 }
                                Flow {
                                    width: parent.width; spacing: 5; visible: s.modelData.same.length > 0
                                    Repeater {
                                        model: s.modelData.same.slice(0, 6)
                                        Txt {
                                            id: sy
                                            required property string modelData
                                            required property int index
                                            text: modelData + (index < Math.min(6, s.modelData.same.length) - 1 ? "," : ""); color: sm.containsMouse ? Theme.accent : Theme.text2; font.pixelSize: Theme.textSm
                                            MouseArea { id: sm; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.see(sy.modelData) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Txt { visible: !Words.panel.busy && win.groups.length === 0; width: parent.width; topPadding: 6; wrapMode: Text.Wrap; color: Theme.text2; text: field.text.trim() === "" ? "Select a word in any app and press ⌃⌘D, or type one here." : win.entry?.near?.length ? "No entry for “" + field.text.trim() + "”. Did you mean:" : "No entry for “" + field.text.trim() + "”." }
            Flow {
                width: parent.width; spacing: 6; visible: win.groups.length === 0 && !!win.entry?.near?.length
                Repeater { model: win.groups.length === 0 ? win.entry?.near ?? [] : []; Txt { id: nr; required property string modelData; text: modelData; font.weight: Font.DemiBold; font.underline: true; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.see(nr.modelData) } } }
            }
        }
    }
    function see(w: string): void { field.text = w; flick.contentY = 0; Words.panel.look(w); }

    Rectangle { x: 14; width: parent.width - 28; height: 1; y: parent.height - 43; color: Theme.separator }
    Row {
        x: 12; y: parent.height - 34; spacing: 8
        component Link: Item {
            id: lk
            property string text
            property string url
            width: lt.implicitWidth + 22; height: 24; opacity: field.text.trim() ? 1 : 0.4
            ControlGlass { knobR_: Qt.rect(0, 0, lk.width, 24); radius: 12; color: Theme.fill; glow: lm.containsMouse ? 0.7 : 0; at: Qt.point(lm.mouseX, lm.mouseY) }
            Txt { id: lt; anchors.centerIn: parent; text: lk.text; font.weight: Font.Medium }
            MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (field.text.trim()) { const u = lk.url + encodeURIComponent(field.text.trim()); Shell.closeAll(); Quickshell.execDetached(["xdg-open", u]); } }
        }
        Link { text: "Search the Web"; url: "https://duckduckgo.com/?q=" }
        Link { text: "Wikipedia"; url: "https://en.wikipedia.org/wiki/Special:Search?search=" }
    }
}
