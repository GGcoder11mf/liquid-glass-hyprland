import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// Notification Center: every card is its own piece of glass (as in Control Center); notifications grouped by app, then the widgets (Calendar, Weather, Up Next-style date).
Popover {
    id: nc
    name: "notifs"
    anchorX: -1
    implicitWidth: 360
    radius: Theme.radiusPanel

    component Card: GlassPiece { host: nc; view: flick; radius: 22 }

    Flickable {
        id: flick
        x: -40; width: nc.implicitWidth + 80         // room for the shadows of the cards
        height: Math.min(contentHeight, nc.maxHeight)
        contentHeight: col.height
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            x: 40; width: nc.implicitWidth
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
                            id: nc1
                            required property var modelData
                            width: group.width
                            height: nCard.implicitHeight
                            NotifCard {
                                id: nCard
                                anchors.fill: parent
                                entry: nc1.modelData
                                onDismissed: Notifs.dismiss(nc1.modelData)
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
                        cell: 19
                    }
                }
                Card {
                    width: (col.width - 10) / 2; height: width
                    TapHandler { onTapped: { Shell.closeAll(); Weather.open(); } }
                    Column {
                        x: 14; y: 12
                        width: parent.width - 28
                        spacing: 0
                        Txt { width: parent.width; text: Weather.location || "Weather"; color: Theme.text; font.weight: Font.DemiBold; font.pixelSize: 12 }
                        Txt { text: Weather.temp + "°"; color: Theme.text; font.family: Theme.display; font.pixelSize: 38; font.weight: Font.Light }
                    }
                    Column {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        width: parent.width - 28
                        Sym { text: Weather.currentIcon; size: 18; fill: 1; color: Theme.text }
                        Txt { width: parent.width; text: Weather.desc; color: Theme.text; font.pixelSize: 11; font.weight: Font.Medium }
                        Txt { text: "H:" + Weather.high + "° L:" + Weather.low + "°"; color: Theme.text2; font.pixelSize: 11 }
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
