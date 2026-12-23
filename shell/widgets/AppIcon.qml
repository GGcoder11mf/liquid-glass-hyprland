import QtQuick
import qs.services

// An app's icon on the common rounded tile (shaders/appicon.frag).
Item {
    id: root
    property real size: 64
    property alias source: img.source
    property bool keep: false                // in the default style leave the icon exactly as it is
    property bool styled: true               // follow System Settings › Appearance › Icons
    property int res: Math.round(size * 1.5)
    property int mode: styled ? Math.max(0, ["default", "dark", "clear", "tinted"].indexOf(Prefs.iconStyle)) : 0
    readonly property bool ready: img.status === Image.Ready
    implicitWidth: size; implicitHeight: size
    Image {
        id: img
        anchors.fill: parent
        sourceSize: Qt.size(root.res, root.res)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true; mipmap: true
        visible: false
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.ready
        property var icon: img
        property real px: 1 / Math.max(1, root.size)
        property real mode: root.mode
        property real keep: root.keep ? 1 : 0
        property color tint: Theme.accents[Prefs.iconTint] ?? Theme.accent
        fragmentShader: Qt.resolvedUrl("../shaders/appicon.frag.qsb")
    }
}
