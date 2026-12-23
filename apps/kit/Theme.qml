pragma Singleton
import QtQuick

// The desktop's design tokens (shell/services/Theme.qml), fed live from System Settings.
QtObject {
    readonly property var p: Os.prefs
    readonly property bool dark: p.dark ?? true
    readonly property bool solid: p.reduceTransparency ?? false
    readonly property bool still: p.reduceMotion ?? false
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

    readonly property color text: dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.86)
    readonly property color text2: dark ? Qt.rgba(1, 1, 1, 0.56) : Qt.rgba(0, 0, 0, 0.52)
    readonly property color text3: dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.28)
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color fillHover: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)
    readonly property color fillPress: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15)
    readonly property color separator: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)

    // window: glass sidebar and toolbar, calmer content
    readonly property bool tinted: p.glassStyle === "tinted"
    readonly property color chrome: dark ? Qt.rgba(0.12, 0.12, 0.14, solid ? 1 : tinted ? 0.78 : 0.56) : Qt.rgba(0.95, 0.95, 0.965, solid ? 1 : tinted ? 0.84 : 0.66)
    readonly property color content: dark ? Qt.rgba(0.10, 0.10, 0.115, solid ? 1 : 0.86) : Qt.rgba(1, 1, 1, solid ? 1 : 0.90)
    readonly property color popup: dark ? Qt.rgba(0.15, 0.15, 0.17, solid ? 1 : 0.86) : Qt.rgba(0.97, 0.97, 0.98, solid ? 1 : 0.88)
    readonly property color sheet: dark ? "#2a2a2d" : "#f6f6f8"
    readonly property color stripe: dark ? Qt.rgba(1, 1, 1, 0.028) : Qt.rgba(0, 0, 0, 0.028)

    readonly property int sm: 11
    readonly property int md: 13
    readonly property int lg: 15
    readonly property int fast: still ? 0 : 130
    readonly property int med: still ? 0 : 200
    readonly property int slow: still ? 0 : 320
}
