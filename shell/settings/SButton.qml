import QtQuick
import qs.services
import qs.widgets

// Push button (macOS bezel style); `primary` = accent filled.
Rectangle {
    id: b
    property string text: ""
    property bool primary: false
    signal clicked
    implicitWidth: l.implicitWidth + 24
    implicitHeight: 24
    radius: 6
    color: primary ? (ma.pressed ? Qt.darker(Theme.accent, 1.15) : Theme.accent) : (ma.pressed ? Theme.fillPress : ma.containsMouse ? Theme.fillHover : Theme.fill)
    Txt { id: l; anchors.centerIn: parent; text: b.text; color: b.primary ? Theme.accentInk : Theme.text; font.weight: Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
