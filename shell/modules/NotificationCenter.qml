import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// Notification Center: notifications grouped by app, then the widgets (Calendar, Weather, Up Next-style date).
Popover {
    id: nc
    name: "notifs"
    anchorX: -1
    implicitWidth: 360
    radius: Theme.radiusPanel

    component Card: Rectangle {
        radius: Theme.radiusTile
        color: Theme.tile
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.5)
    }

    Flickable {
        width: nc.implicitWidth
        height: Math.min(contentHeight, nc.maxHeight)
        contentHeight: col.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            x: 12
            width: parent.width - 24
            topPadding: 12
            bottomPadding: 12
            spacing: 10

            // header
            Item {
                visible: Notifs.count > 0
                width: parent.width; height: 22
                Txt { x: 4; anchors.verticalCenter: parent.verticalCenter; text: "Notifications"; font.weight: Font.Bold; font.pixelSize: Theme.textLg }
                Hover {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: clr.implicitWidth + 16; height: 22; radius: 11
                    color: hovered ? Theme.fillHover : Theme.fill
                    Txt { id: clr; anchors.centerIn: parent; text: "Clear All"; font.pixelSize: Theme.textSm; font.weight: Font.Medium }
                    onClicked: Notifs.clear()
                }
            }

            Repeater {
                model: Notifs.groups
                Column {
                    id: group
                    required property var modelData
                    property bool expanded: false
                    width: col.width
                    spacing: 6
                    Item {
                        visible: group.modelData.items.length > 1
                        width: parent.width; height: 18
                        Txt { x: 4; text: group.modelData.app; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold; color: Theme.text2 }
                        Txt {
                            anchors.right: parent.right; anchors.rightMargin: 4
                            text: group.expanded ? "Show Less" : group.modelData.items.length + " notifications"
                            font.pixelSize: Theme.textSm; color: Theme.text2
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: group.expanded = !group.expanded }
                        }
                    }
                    Repeater {
                        model: group.expanded ? group.modelData.items : group.modelData.items.slice(0, 1)
                        Card {
                            required property var modelData
                            width: group.width
                            height: nCard.implicitHeight
                            NotifCard {
                                id: nCard
                                anchors.fill: parent
                                entry: parent.modelData
                                onDismissed: Notifs.dismiss(parent.modelData)
                            }
                        }
                    }
                }
            }

            // widgets
            Row {
                spacing: 10
                Card {
                    width: (col.width - 10) / 2; height: width
                    MiniCalendar {
                        anchors.centerIn: parent
                        cell: 20
                    }
                }
                Card {
                    width: (col.width - 10) / 2; height: width
                    gradient: Gradient {
                        GradientStop { position: 0; color: Weather.night ? "#1c2a52" : "#3b82d6" }
                        GradientStop { position: 1; color: Weather.night ? "#0f1630" : "#5aa7ea" }
                    }
                    Column {
                        x: 14; y: 12
                        width: parent.width - 28
                        spacing: 0
                        Txt { width: parent.width; text: Weather.location || "Weather"; color: "white"; font.weight: Font.DemiBold; font.pixelSize: 12 }
                        Txt { text: Weather.temp + "°"; color: "white"; font.family: Theme.display; font.pixelSize: 38; font.weight: Font.Light }
                    }
                    Column {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        width: parent.width - 28
                        Sym { text: Weather.currentIcon; size: 18; fill: 1; color: "white" }
                        Txt { width: parent.width; text: Weather.desc; color: "white"; font.pixelSize: 11; font.weight: Font.Medium }
                        Txt { text: "H:" + Weather.high + "° L:" + Weather.low + "°"; color: Qt.rgba(1, 1, 1, 0.8); font.pixelSize: 11 }
                    }
                }
            }
            Card {
                width: col.width; height: 64
                Column {
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    Txt { text: Qt.formatDate(new Date(), "dddd").toUpperCase(); color: Theme.red; font.pixelSize: 11; font.weight: Font.Bold }
                    Txt { text: Qt.formatDate(new Date(), "d MMMM yyyy"); font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
                }
                Txt {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifs.count ? "" : "No Notifications"
                    color: Theme.text2
                    font.pixelSize: Theme.textSm
                }
            }
        }
    }
}
