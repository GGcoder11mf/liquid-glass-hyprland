import QtQuick
import Quickshell.Widgets
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    Component.onCompleted: { Saver.previews++; if (!Saver.on) Saver.t = 60; }
    Component.onDestruction: Saver.previews--
    Group {
        title: "Screen Saver"
        footer: "Runs while you are away; a key or a movement brings everything back. When the screen locks meanwhile, the picture goes on in front of the lock screen."
        Item {
            width: parent.width; height: grid.height + 24
            Grid {
                id: grid
                x: 12; y: 12; columns: 3; spacing: 12
                Repeater {
                    model: Saver.kinds.concat([{ id: "random", name: "Random" }])
                    Column {
                        id: k
                        required property var modelData
                        readonly property bool on: Prefs.saver === modelData.id
                        width: (pane.width - 48) / 3; spacing: 5
                        Item {
                            width: parent.width; height: width * 9 / 16
                            ClippingRectangle {
                                anchors.fill: parent; radius: 10; color: "#111"
                                SaverView { visible: k.modelData.id !== "random"; anchors.fill: parent; small: true; kind: k.modelData.id === "random" ? "silk" : k.modelData.id }
                                Sym { visible: k.modelData.id === "random"; anchors.centerIn: parent; text: "shuffle"; size: 30; color: "white" }
                            }
                            Rectangle { anchors.fill: parent; anchors.margins: -3; radius: 13; color: "transparent"; border.width: 2.5; border.color: Theme.accent; visible: k.on }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.saver = k.modelData.id; onDoubleClicked: Saver.start() }
                        }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: k.modelData.name; font.pixelSize: 12; font.weight: k.on ? Font.DemiBold : Font.Normal }
                    }
                }
            }
        }
        SChoice { label: "Start when inactive"; key: "saverAfter"; options: [0, 1, 2, 3, 5, 10, 15, 20, 30, 60].map(m => ({ value: m, label: m === 0 ? "Never" : m === 1 ? "After 1 minute" : m === 60 ? "After 1 hour" : "After " + m + " minutes" })) }
        SToggle { label: "Show the time"; key: "saverClock" }
        SRow { label: "Try it"; sub: "Also: a hot corner, or “Start Screen Saver” in Spotlight"; SButton { text: "Start"; onClicked: Saver.start() } }
    }
}
