import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    property var groups: []
    function keyName(mod, key) {
        // as printed on the keyboard; the menus use Apple's symbols
        const m = (mod & 4 ? "Ctrl + " : "") + (mod & 64 ? "⌘ Win + " : "") + (mod & 8 ? "Alt + " : "") + (mod & 1 ? "Shift + " : "");
        const names = { Space: "Space", Return: "Enter", Escape: "Esc", Tab: "Tab", period: ".", Up: "↑", Down: "↓", Left: "←", Right: "→", Comma: ",", Slash: "/",
            Grave: "`", Print: "PrtSc", BackSpace: "Backspace", Delete: "Del" };
        let k = names[key] ?? key;
        if (k.length === 1) k = k.toUpperCase();
        if (key.startsWith("XF86")) k = key.replace("XF86Audio", "").replace("XF86", "");
        return m + k;
    }
    Process {
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const by = {};
                    for (const b of JSON.parse(text)) {
                        if (!b.description || !b.description.includes(" › ")) continue;
                        const [cat, desc] = b.description.split(" › ");
                        (by[cat] = by[cat] ?? []).push({ desc, keys: pane.keyName(b.modmask, b.key) });
                    }
                    pane.groups = Object.keys(by).map(k => ({ title: k, items: by[k] }));
                } catch (e) {}
            }
        }
    }
    Group {
        title: "Keyboard"
        SSlider { label: "Key repeat rate"; key: "repeatRate"; from: 5; to: 80; step: 1; fmt: v => Math.round(v) + "/s" }
        SSlider { label: "Delay until repeat"; key: "repeatDelay"; from: 150; to: 1000; step: 10; fmt: v => Math.round(v) + " ms" }
        SText { label: "Layout"; sub: "XKB layouts, comma-separated (e.g. us,de)"; key: "kbLayout"; placeholder: "us" }
        SText { label: "Variant"; sub: "Optional XKB variant (e.g. dvorak, colemak)"; key: "kbVariant"; placeholder: "default" }
        SToggle { label: "Num Lock on at login"; key: "numlock" }
    }
    Replacements {}
    Txt {
        width: parent.width; leftPadding: 10; rightPadding: 10; wrapMode: Text.Wrap; color: Theme.text2; font.pixelSize: Theme.textSm
        text: "In menus the keys are written as on a Mac:  ⌘ is the Windows key,  ⌃ is Ctrl,  ⌥ is Alt,  ⇧ is Shift."
    }
    Repeater {
        model: pane.groups
        Group {
            id: sg
            required property var modelData
            title: "Shortcuts · " + modelData.title
            Repeater {
                model: sg.modelData.items
                SRow {
                    id: sr
                    required property var modelData
                    label: modelData.desc
                    Rectangle {
                        width: kl.implicitWidth + 14; height: 22; radius: 5
                        color: Theme.fill
                        border.width: 1; border.color: Theme.separator
                        Txt { id: kl; anchors.centerIn: parent; text: sr.modelData.keys; font.family: Theme.font; font.weight: Font.Medium; color: Theme.text }
                    }
                }
            }
        }
    }
}
