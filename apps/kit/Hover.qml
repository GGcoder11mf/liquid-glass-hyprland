import QtQuick
Rectangle {
    id: root
    property bool active: false
    property color activeColor: Theme.fillPress
    property alias hovered: hh.hovered
    property alias pressed: ma.pressed
    property alias mouse: ma
    property string tip: ""
    signal clicked(var mouse)
    signal rightClicked(var mouse)
    signal middleClicked(var mouse)
    radius: Math.min(width, height) / 2 < 15 ? Math.min(width, height) / 2 : 8          // small buttons are round
    color: active ? activeColor : !enabled ? "transparent" : ma.pressed ? Theme.fillPress : hh.hovered ? Theme.fillHover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    HoverHandler { id: hh }              // unlike MouseArea it notices the pointer leaving onto a web page
    MouseArea {
        id: ma
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: tip.hush = true
        onClicked: m => m.button === Qt.RightButton ? root.rightClicked(m) : m.button === Qt.MiddleButton ? root.middleClicked(m) : root.clicked(m)
    }
    Tip { id: tip; text: root.tip; on: hh.hovered && !ma.pressed }
}
