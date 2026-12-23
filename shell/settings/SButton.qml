import QtQuick
import qs.services
import qs.widgets

// Push button: a capsule of glass that lights up under the pointer; `primary` = accent filled.
Item {
    id: b
    property string text: ""
    property bool primary: false
    signal clicked
    implicitWidth: l.implicitWidth + 24
    implicitHeight: 24
    property real give: ma.pressed ? 1 : 0
    Behavior on give { NumberAnimation { duration: Prefs.reduceMotion ? 0 : ma.pressed ? 90 : 260; easing.type: Easing.OutBack } }
    scale: 1 + 0.035 * give
    property real lit: ma.pressed ? 1.3 : ma.containsMouse ? 0.7 : 0
    Behavior on lit { NumberAnimation { duration: Theme.med } }
    ControlGlass { knobR_: Qt.rect(0, 0, b.width, b.height); color: b.primary ? Theme.accent : Theme.fill; at: Qt.point(ma.mouseX, ma.mouseY); glow: b.lit }
    Txt { id: l; anchors.centerIn: parent; text: b.text; color: b.primary ? Theme.accentInk : Theme.text; font.weight: Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
