pragma Singleton
import QtQuick
// The desktop's settings, as the shell last wrote them (shell/services/Login.qml → theme.conf.user).
QtObject {
    function s(k, d) { const v = config[k]; return v === undefined || v === null || String(v) === "" ? d : String(v); }
    function n(k, d) { const v = parseFloat(s(k, "")); return isFinite(v) ? v : d; }
    function b(k, d) { const v = s(k, ""); return v === "" ? d : v === "true" || v === "1"; }
    readonly property bool clock24h: b("clock24h", false)
    readonly property string clockFace: s("clockFace", "classic")
    readonly property string clockStyle: s("clockStyle", "glass")
    readonly property string clockColor: s("clockColor", "auto")
    readonly property string clockFont: s("clockFont", "Inter Display")
    readonly property int clockWeight: n("clockWeight", 650)
    readonly property real clockWide: n("clockWide", 1)
    readonly property real clockStretch: n("clockStretch", 1)
    readonly property bool clockShowSecs: b("clockShowSecs", false)
    readonly property bool clockShowDate: b("clockShowDate", true)
    property string clockPos: s("clockPos", "auto")
    property real clockDX: n("clockDX", 0.5)
    property real clockDY: n("clockDY", 0.3)
    property real clockSize: n("clockSize", 1)
    readonly property bool dark: b("dark", true)
    readonly property string accent: s("accent", "blue")
    readonly property bool reduceMotion: b("reduceMotion", false)
    readonly property bool reduceTransparency: b("reduceTransparency", false)
    readonly property real glassBulb: n("glassBulb", 18)
    readonly property real glassRefraction: n("glassRefraction", 34)
    readonly property real glassAberration: n("glassAberration", 0.1)
}
