import QtQuick
import Kit
// icon or thumbnail of a file
Item {
    id: f
    property string icon
    property string thumb
    property bool link: false
    property bool dim: false
    property int px: width > 256 ? 512 : width > 128 ? 256 : 256
    opacity: dim ? 0.45 : 1
    Image {
        anchors.fill: parent
        visible: t.status !== Image.Ready
        source: f.icon ? "image://icon/" + encodeURIComponent(f.icon) : ""
        sourceSize: Qt.size(f.width > 40 ? 160 : 64, f.width > 40 ? 160 : 64)
        fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
    }
    Image {
        id: t
        anchors.fill: parent; anchors.margins: f.width > 40 ? 2 : 0
        source: f.thumb; asynchronous: true; smooth: true; mipmap: true
        sourceSize: Qt.size(f.px, f.px)
        fillMode: Image.PreserveAspectFit
        Rectangle { visible: t.status === Image.Ready && f.width > 40; anchors.centerIn: parent; width: t.paintedWidth; height: t.paintedHeight; radius: 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(0.5, 0.5, 0.5, 0.35) }
    }
    Rectangle { visible: f.link; width: Math.max(12, f.width * 0.24); height: width; radius: width / 4; anchors { left: parent.left; bottom: parent.bottom } color: "white"; border.width: 1; border.color: "#40000000"; Sym { anchors.centerIn: parent; text: "shortcut"; size: parent.width * 0.8; color: "#333" } }
}
