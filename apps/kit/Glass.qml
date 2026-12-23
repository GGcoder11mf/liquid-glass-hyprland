import QtQuick
// The window's sheet of glass, with the sidebar as an inset panel on it.
Rectangle {
    property real side: 0                   // sidebar width, 0 = none
    property color tint: Theme.window
    color: tint
    Rectangle {
        visible: parent.side > 1; x: 7; y: 7; width: parent.side - 7; height: parent.height - 14; radius: 12
        id: panel; color: "transparent"
        ControlGlass { knobR_: Qt.rect(0, 0, panel.width, panel.height); radius: panel.radius; color: Theme.side; rim: 1.15 }
    }
}
