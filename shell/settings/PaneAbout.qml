import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

Column {
    id: about
    property bool compact: false
    spacing: compact ? 14 : 22
    Component.onCompleted: Sys.refresh()
    Item {
        width: parent.width; height: 170
        Column {
            anchors.centerIn: parent
            spacing: 8
            // the display, showing your wallpaper
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 150; height: 104
                Rectangle {
                    width: 150; height: 92; radius: 8
                    color: "#1c1c1e"
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                    ClippingRectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 5
                        Image { anchors.fill: parent; source: "file://" + Wall.current; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(300, 180); asynchronous: true }
                    }
                }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 92; width: 30; height: 8; color: "#3a3a3c" }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 100; width: 56; height: 4; radius: 2; color: "#48484a" }
            }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Sys.host; font.family: Theme.display; font.pixelSize: 22; font.weight: Font.Bold }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Sys.distro; color: Theme.text2 }
        }
    }
    Group {
        SInfo { visible: !about.compact; label: "Name"; value: Sys.host }
        SInfo { label: "Chip"; value: Sys.cpu }
        SInfo { label: "Graphics"; value: Sys.gpu }
        SInfo { label: "Memory"; value: Sys.memory }
        SInfo { label: "Startup disk"; value: Sys.disk }
        SInfo { visible: !about.compact; label: "Kernel"; value: Sys.kernel }
        SInfo { visible: !about.compact; label: "Uptime"; value: Sys.uptime }
    }
    SButton {
        visible: about.compact
        anchors.horizontalCenter: parent.horizontalCenter
        text: "More Info…"
        onClicked: { Shell.aboutOpen = false; Shell.openSettings("general"); }
    }
    Group {
        visible: !about.compact
        title: "Shell"
        SRow { label: "Restart the desktop shell"; sub: "Reloads the menu bar, Dock and every panel"; SButton { text: "Restart"; onClicked: Shell.script("start.sh", ["shell"]) } }
        SRow { label: "Reset all settings"; sub: "Every option in System Settings returns to its default"; SButton { text: "Reset…"; onClicked: Prefs.reset(Prefs._keys.filter(k => k !== "dockPinned" && k !== "launches")) } }
    }
}
