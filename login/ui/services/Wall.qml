pragma Singleton
import QtQuick
QtObject {
    readonly property bool layered: Prefs.b("layered", false)
    readonly property bool lightTop: Prefs.b("lightTop", false)
    readonly property color timeTint: Prefs.s("tint", "transparent")
    function cover(x, y, w, h, asp) { return Prefs.b("faint", false) ? [1, 1] : [0, 0]; }       // the desktop worked out the place already
}
