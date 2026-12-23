pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Text for the field that has the keyboard (plugins/liquidglass/typing.hpp). Apps that can't take it that way get it pasted.
// Also: where the text cursor is, so that a panel can open beside it.
Singleton {
    id: root
    property string text: ""
    property bool once: false
    property rect caret                      // on the screen; empty: unknown
    signal caretKnown
    function insert(t: string): void { if (!t) return; text = t; once = true; go.restart(); }
    // the panel is still closing: the window gets the keyboard back first
    Timer { id: go; interval: 130; onTriggered: root.send() }
    function send(): void { eval_("if hl.plugin.liquidglass and hl.plugin.liquidglass.insert then hl.plugin.liquidglass.insert(" + lua(text) + ") else hl.dispatch(hl.dsp.event('macos-paste')) end"); }
    function lua(s: string): string {        // any text as a Lua string: every byte that could mean something is written as a number
        return '"' + unescape(encodeURIComponent(s)).replace(/[^A-Za-z0-9 ]/g, c => "\\" + String(c.charCodeAt(0)).padStart(3, "0")) + '"';
    }
    function askCaret(): void { caret = Qt.rect(0, 0, 0, 0); eval_("if hl.plugin.liquidglass and hl.plugin.liquidglass.caret then hl.plugin.liquidglass.caret() end"); late.restart(); }
    function eval_(code: string): void { Quickshell.execDetached(["hyprctl", "eval", code]); }
    Timer { id: late; interval: 120; onTriggered: root.caretKnown() }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name !== "custom") return;
            if (e.data === "macos-paste" && root.once) {
                root.once = false;
                Quickshell.execDetached(["wl-copy", "--", root.text]);
                pasteIn.restart();
            } else if (e.data.startsWith("macos-caret") && late.running) {
                const p = e.data.split(",").slice(1).map(Number), s = Shell.screen;
                late.stop();
                if (p.length === 4) root.caret = Qt.rect(p[0] - (s?.x ?? 0), p[1] - (s?.y ?? 0), p[2], p[3]);
                root.caretKnown();
            }
        }
    }
    readonly property bool terminal: /^(foot|kitty|alacritty|org\.kde\.konsole|com\.mitchellh\.ghostty|org\.wezfurlong\.wezterm)/i.test(Windows.activeClass)
    Timer { id: pasteIn; interval: 90; onTriggered: Menus.sendKeys(root.terminal ? "CTRL SHIFT" : "CTRL", "V") }

    // text replacement (System Settings › Keyboard)
    readonly property string table: !Prefs.replaceText ? "" : Prefs.replacements.filter(r => r.from && r.to).map(r => [r.from, r.to].map(s => s.replace(/\\/g, "\\\\").replace(/\n/g, "\\n").replace(/\t/g, "\\t")).join("\t")).join("\n")
    onTableChanged: if (Prefs.loaded) sync()
    function sync(): void { eval_("if hl.plugin.liquidglass and hl.plugin.liquidglass.replacements then hl.plugin.liquidglass.replacements(" + lua(table) + ") end"); }
}
