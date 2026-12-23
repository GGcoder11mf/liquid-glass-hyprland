import QtQuick
import Kit
// icon or thumbnail of a file
Item {
    id: f
    property string icon
    property string thumb
    property bool link: false
    property string look                      // a folder's own "colour|symbol", see CustomizeSheet.qml
    readonly property var lk: look.split("|")
    readonly property var looks: ({ blue: "#2f8cf0", purple: "#a55be0", pink: "#ec5a9a", red: "#e8483f", orange: "#f08a24", yellow: "#efbb1e", green: "#46b250", teal: "#2fa9a6", grey: "#8a8f98", black: "#3c3f45" })
    property bool dim: false
    property int px: width > 256 ? 512 : width > 128 ? 256 : 256
    opacity: dim ? 0.45 : 1
    Image {
        id: base
        anchors.fill: parent
        visible: t.status !== Image.Ready && !f.lk[0]
        source: f.icon ? "image://icon/" + encodeURIComponent(f.icon) : ""
        sourceSize: Qt.size(f.width > 40 ? 160 : 64, f.width > 40 ? 160 : 64)
        fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
    }
    Loader {
        anchors.fill: parent
        active: f.look !== ""
        sourceComponent: Item {
            ShaderEffect {
                anchors.fill: parent
                visible: !!f.lk[0] && base.status === Image.Ready
                property var src: base
                property color tone: f.looks[f.lk[0]] ?? "#2f8cf0"
                fragmentShader: "qrc:/qt/qml/Cove/folder.frag.qsb"
            }
            readonly property bool sym: /^[a-z_0-9]+$/.test(f.lk[1] ?? "")
            Sym { visible: parent.sym; anchors.centerIn: parent; anchors.verticalCenterOffset: f.height * 0.07; text: parent.sym ? f.lk[1] : ""; size: Math.max(7, f.width * 0.40); fill: 1; color: Qt.rgba(1, 1, 1, 0.88) }
            Text { visible: !parent.sym; anchors.centerIn: parent; anchors.verticalCenterOffset: f.height * 0.07; text: parent.sym ? "" : f.lk[1] ?? ""; font.pixelSize: Math.max(7, f.width * 0.36); font.family: "Noto Color Emoji" }
        }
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
