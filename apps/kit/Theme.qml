pragma Singleton
import QtQuick

// The desktop's design tokens (shell/services/Theme.qml), fed live from System Settings.
QtObject {
    readonly property var p: Os.prefs
    readonly property bool dark: p.dark ?? true
    readonly property bool solid: p.reduceTransparency ?? false
    readonly property bool still: p.reduceMotion ?? false
    readonly property bool flatButtons: !(p.glassButtons ?? true)
    readonly property bool menuIcons: p.menuIcons ?? true
    readonly property bool buttonSymbols: !(p.titlebarIconsOnHover ?? true)
    readonly property string font: "Inter Variable"
    readonly property string display: "Inter Display"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string symbols: "Material Symbols Rounded"

    readonly property var accents: ({
        blue: dark ? "#0a84ff" : "#007aff", purple: dark ? "#bf5af2" : "#a550a7", pink: dark ? "#ff375f" : "#f74f9e",
        red: dark ? "#ff453a" : "#ff3b30", orange: dark ? "#ff9f0a" : "#ff9500", yellow: dark ? "#ffd60a" : "#ffcc00",
        green: dark ? "#30d158" : "#28cd41", graphite: dark ? "#8e8e93" : "#8c8c8c" })
    readonly property color accent: accents[p.accent] ?? accents.blue
    readonly property color accentInk: p.accent === "yellow" ? "#1d1d1f" : "#ffffff"
    readonly property color red: accents.red
    readonly property color orange: accents.orange
    readonly property color yellow: accents.yellow
    readonly property color green: accents.green

    readonly property bool hard: p.contrast ?? false
    readonly property color text: dark ? Qt.rgba(1, 1, 1, hard ? 1 : 0.92) : Qt.rgba(0, 0, 0, hard ? 1 : 0.86)
    readonly property color text2: dark ? Qt.rgba(1, 1, 1, hard ? 0.82 : 0.56) : Qt.rgba(0, 0, 0, hard ? 0.78 : 0.52)
    readonly property color text3: dark ? Qt.rgba(1, 1, 1, hard ? 0.62 : 0.30) : Qt.rgba(0, 0, 0, hard ? 0.58 : 0.28)
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, hard ? 0.20 : 0.10) : Qt.rgba(0, 0, 0, hard ? 0.14 : 0.06)
    readonly property color fillHover: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)
    readonly property color fillPress: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15)
    readonly property color separator: dark ? Qt.rgba(1, 1, 1, hard ? 0.45 : 0.10) : Qt.rgba(0, 0, 0, hard ? 0.45 : 0.10)

    // One material for every window, the same as System Settings (shell/services/Theme.qml): a single sheet of glass,
    // clear or tinted (System Settings › Appearance). Nothing inside a window may paint a second, more opaque sheet.
    readonly property bool tinted: p.glassStyle === "tinted"
    readonly property real sheetA: solid ? 1 : (dark ? 0.55 : 0.60) + (dark ? 0.27 : 0.22) * Math.max(p.glassTint ?? (tinted ? 1 : 0), hard ? 1 : 0)
    readonly property color window: dark ? Qt.rgba(0.085, 0.085, 0.10, sheetA) : Qt.rgba(0.97, 0.97, 0.98, sheetA)
    readonly property color side: dark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(1, 1, 1, 0.34)          // inset sidebar panel
    readonly property color sideEdge: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.55)
    readonly property color popup: dark ? Qt.rgba(0.15, 0.15, 0.17, solid ? 1 : tinted ? 0.90 : 0.80) : Qt.rgba(0.97, 0.97, 0.98, solid ? 1 : tinted ? 0.92 : 0.84)
    readonly property color sheet: dark ? "#2a2a2d" : "#f6f6f8"
    readonly property color stripe: dark ? Qt.rgba(1, 1, 1, 0.028) : Qt.rgba(0, 0, 0, 0.028)

    readonly property int sm: 11
    readonly property int md: 13
    readonly property int lg: 15
    readonly property int fast: still ? 0 : 130
    readonly property int med: still ? 0 : 200
    readonly property int slow: still ? 0 : 320
}
