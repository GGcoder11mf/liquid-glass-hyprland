pragma Singleton
import QtQuick
import Quickshell

// Design tokens: one place for every colour, font, size and motion curve.
// Metrics are on a 4 px grid; everything else derives from them, so nothing is hand-nudged.
Singleton {
    id: root

    readonly property bool dark: Prefs.dark

    // ── Type ─────────────────────────────────────────────
    readonly property string font: "Inter Variable"      // SF Pro Text stand-in
    readonly property string display: "Inter Display"    // SF Pro Display stand-in (large sizes)
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string symbols: "Material Symbols Rounded"

    // ── Accent ───────────────────────────────────────────
    readonly property var accents: ({
        blue:     dark ? "#0a84ff" : "#007aff",
        purple:   dark ? "#bf5af2" : "#a550a7",
        pink:     dark ? "#ff375f" : "#f74f9e",
        red:      dark ? "#ff453a" : "#ff3b30",
        orange:   dark ? "#ff9f0a" : "#ff9500",
        yellow:   dark ? "#ffd60a" : "#ffcc00",
        green:    dark ? "#30d158" : "#28cd41",
        graphite: dark ? "#8e8e93" : "#8c8c8c"
    })
    readonly property color accent: accents[Prefs.accent] ?? accents.blue
    readonly property color accentInk: Prefs.accent === "yellow" ? "#1d1d1f" : "#ffffff"
    readonly property color red: dark ? "#ff453a" : "#ff3b30"
    readonly property color orange: dark ? "#ff9f0a" : "#ff9500"
    readonly property color yellow: dark ? "#ffd60a" : "#ffcc00"
    readonly property color green: dark ? "#30d158" : "#28cd41"

    // ── Text ─────────────────────────────────────────────
    // `hard`: System Settings › Accessibility › Increase contrast
    readonly property bool hard: Prefs.contrast
    readonly property color text: dark ? Qt.rgba(1, 1, 1, hard ? 1 : 0.92) : Qt.rgba(0, 0, 0, hard ? 1 : 0.86)
    readonly property color text2: dark ? Qt.rgba(1, 1, 1, hard ? 0.82 : 0.56) : Qt.rgba(0, 0, 0, hard ? 0.78 : 0.52)
    readonly property color text3: dark ? Qt.rgba(1, 1, 1, hard ? 0.62 : 0.30) : Qt.rgba(0, 0, 0, hard ? 0.58 : 0.28)

    // ── Surfaces ─────────────────────────────────────────
    // Glass tints stay above Hyprland's ignore_alpha (0.2) so the compositor blurs behind them.
    readonly property real _solid: Prefs.reduceTransparency ? 0.55 : hard ? 0.22 : 0
    // Liquid Glass: "clear" = the lens is see-through (tint only for legibility), "tinted" = more opaque
    readonly property bool clear: Prefs.glassStyle === "clear"
    readonly property real _k: 1 + 1.2 * Prefs.glassTint
    // lens clarity per material lives in the liquidglass plugin (:clear / :panel layers), set by HyprSync
    readonly property color glass: dark ? Qt.rgba(0.24, 0.24, 0.27, Math.min(0.95, 0.11 * _k + _solid)) : Qt.rgba(1, 1, 1, Math.min(0.95, 0.16 * _k + _solid))
    readonly property color glassThick: dark ? Qt.rgba(0.20, 0.20, 0.23, Math.min(0.95, 0.20 * _k + _solid)) : Qt.rgba(0.98, 0.98, 0.99, Math.min(0.95, 0.30 * _k + _solid))
    readonly property color glassClear: dark ? Qt.rgba(0.30, 0.30, 0.34, Math.min(0.95, 0.05 * _k + _solid)) : Qt.rgba(1, 1, 1, Math.min(0.95, 0.07 * _k + _solid))
    readonly property real rimStrength: dark ? 0.85 : 1.0
    readonly property real outline: dark ? 0.0 : 0.55

    // controls sitting on glass
    // windows (System Settings): the same numbers as apps/kit/Theme.qml
    readonly property real sheetA: Prefs.reduceTransparency ? 1 : (dark ? 0.55 : 0.60) + (dark ? 0.27 : 0.22) * Math.max(Prefs.glassTint, hard ? 1 : 0)
    readonly property color window: dark ? Qt.rgba(0.085, 0.085, 0.10, sheetA) : Qt.rgba(0.97, 0.97, 0.98, sheetA)
    readonly property color side: dark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(1, 1, 1, 0.34)
    readonly property color sideEdge: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.55)
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, hard ? 0.20 : 0.10) : Qt.rgba(0, 0, 0, hard ? 0.14 : 0.06)
    readonly property color fillHover: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color fillPress: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15)
    readonly property color tile: dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.55)
    readonly property color tileOff: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color separator: dark ? Qt.rgba(1, 1, 1, hard ? 0.45 : 0.12) : Qt.rgba(0, 0, 0, hard ? 0.45 : 0.10)
    readonly property color shadow: Qt.rgba(0, 0, 0, dark ? 0.32 : 0.16)

    // menu bar text sits straight on the wallpaper
    readonly property color barText: Prefs.menuBarBackground ? text : Wall.lightTop ? Qt.rgba(0, 0, 0, 0.85) : "#ffffff"
    readonly property bool barDarkText: Prefs.menuBarBackground ? !dark : Wall.lightTop

    // ── Metrics ──────────────────────────────────────────
    readonly property int barHeight: 30
    readonly property int barPad: 10           // menu bar side padding
    readonly property int gap: 8               // gap between a panel and the menu bar / screen edge
    // measured on Apple's own 2x pictures of macOS 26
    readonly property int radiusMenu: 13
    readonly property int radiusWindow: 26      // windows with a toolbar; the sidebar sits 8 inside it, so 18
    readonly property int light: 14             // window buttons: size, and the gap between them
    readonly property int lightGap: 9
    readonly property int radiusPanel: 22
    readonly property int radiusTile: 16
    readonly property int radiusControl: 8
    readonly property real corner: 2.6         // continuous-corner exponent (shader + Hyprland rounding_power)
    readonly property int menuItemH: 24
    readonly property int menuPad: 5           // inset of the highlight inside a menu
    readonly property int textSm: 11
    readonly property int textMd: 13
    readonly property int textLg: 15

    // ── Motion ───────────────────────────────────────────
    readonly property int fast: 140
    readonly property int med: 200
    readonly property int slow: 320
    readonly property int ease: Easing.OutCubic
    readonly property int spring: Easing.OutBack
}
