import QtQuick
import qs.services
// "… Settings…" row at the bottom of a status menu
Hover {
    property string text
    width: parent?.width ?? 200
    height: 28
    radius: 8
    Txt { x: 10; anchors.verticalCenter: parent.verticalCenter; text: parent.text; font.weight: Font.Medium }
}
