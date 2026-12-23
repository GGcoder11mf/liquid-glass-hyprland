import QtQuick

// An app's icon on the common rounded tile (shaders/appicon.frag).
Item {
    id: root
    property real size: 64
    property alias source: img.source
    readonly property bool ready: img.status === Image.Ready
    implicitWidth: size; implicitHeight: size
    Image {
        id: img
        anchors.fill: parent
        sourceSize: Qt.size(Math.round(root.size * 1.5), Math.round(root.size * 1.5))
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
        fragmentShader: Qt.resolvedUrl("../shaders/appicon.frag.qsb")
    }
}
