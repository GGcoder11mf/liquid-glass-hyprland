import QtQuick
import Kit
// site icon, or the first letter on a calm tile
Item {
    id: f
    property string icon: ""
    property string host: ""
    property int size: 16
    width: size; height: size
    Rectangle { anchors.fill: parent; visible: im.status !== Image.Ready; radius: f.size * 0.24; color: f.host ? Qt.hsla((f.host.split("").reduce((a, c) => (a * 31 + c.charCodeAt(0)) % 360, 7)) / 360, 0.45, Theme.dark ? 0.42 : 0.58, 1) : "transparent"
        Txt { anchors.centerIn: parent; text: f.host.replace(/^www\./, "").charAt(0).toUpperCase(); color: "white"; font.pixelSize: Math.round(f.size * 0.58); font.weight: Font.DemiBold }
        Sym { anchors.centerIn: parent; visible: !f.host; text: "language"; size: f.size; color: Theme.text2 } }
    Image { id: im; anchors.fill: parent; source: f.icon; sourceSize: Qt.size(f.size * 2, f.size * 2); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true }
}
