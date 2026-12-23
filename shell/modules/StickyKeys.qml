import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.widgets

// The modifier keys that Sticky Keys is holding down (plugins/liquidglass/sticky.hpp), in the top right corner.
GlassHost {
    id: win
    name: "sticky"; uid: 48
    keys: WlrKeyboardFocus.None
    through: true
    radius: 20
    property string held: ""
    property string locked: ""
    property var list: []
    readonly property var glyphs: ({ c: "⌃", a: "⌥", s: "⇧", m: "⌘" })
    shown: held + locked !== ""
    want: Qt.rect((screen?.width ?? 1920) - Math.max(1, list.length) * 56 - 20, Theme.barHeight + 12, Math.max(1, list.length) * 56 + 8, 64)
    origin: 1
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name !== "custom" || !e.data.startsWith("macos-sticky,")) return;
            const p = e.data.split(",");
            win.held = p[1]; win.locked = p[2];
            const l = "casm".split("").filter(k => (p[1] + p[2]).includes(k));
            if (l.length) win.list = l;
        }
    }
    Row {
        x: 4; anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: win.list
            Item {
                id: k
                required property string modelData
                readonly property bool lock: win.locked.includes(modelData)
                width: 56; height: 56
                Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 14; color: k.lock ? Theme.accent : "transparent"; Behavior on color { ColorAnimation { duration: 160 } } }
                Txt { anchors.centerIn: parent; text: win.glyphs[k.modelData]; font.pixelSize: 28; font.weight: Font.Medium; color: k.lock ? Theme.accentInk : Theme.text }
            }
        }
    }
}
