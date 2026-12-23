pragma Singleton
import QtQuick
QtObject {
    readonly property string font: "Inter Variable"
    readonly property string symbols: "Material Symbols Rounded"
    readonly property int textMd: 13
    readonly property color text: "white"
    readonly property var accents: ({ blue: "#0a84ff", purple: "#bf5af2", pink: "#ff375f", red: "#ff453a", orange: "#ff9f0a", yellow: "#ffd60a", green: "#30d158", graphite: "#8e8e93" })
    readonly property color accent: accents[Prefs.accent] ?? accents.blue
}
