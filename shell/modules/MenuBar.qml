import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services
import qs.widgets

// Tahoe menu bar: transparent over the wallpaper (optional glass strip), Apple menu, bold app name,
// real app menus, status items, Control Center, Spotlight and the clock.
// Pills are 24 px tall, centred in the 30 px bar (3 px above and below), 10 px inner padding.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: Prefs.menuBarBackground ? "macos-glass-bar:r0:clear" : "macos-bar"
        anchors { top: true; left: true; right: true }
        implicitHeight: Theme.barHeight
        exclusiveZone: Theme.barHeight
        color: "transparent"

        readonly property bool menuFromBar: Shell.popup === "menu" && Shell.menuOwner.startsWith("bar:")
        // something of the menu bar is open: the pointer only has to pass over another item to open that one
        property real lastX: -1
        readonly property bool sliding: menuFromBar || ["control", "notifs", "network", "bluetooth", "sound", "media"].includes(Shell.popup)
        readonly property color ink: Theme.barText
        readonly property color pillActive: Theme.barDarkText ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22)

        function openMenu(id: string, item: Item, items: var): void {
            const p = item.mapToItem(null, 0, 0);
            Shell.openMenu("bar:" + id, items, bar.modelData.x + p.x, Theme.barHeight + 3, false);
        }

        Glass {
            visible: Prefs.menuBarBackground
            anchors.fill: parent
            radius: 0
            rim: 0
            outline: 0
            sheen: 0
            tint: Theme.glassThick
        }

        // ── one pill: text and/or symbol, highlighted while its menu is open ──
        component Pill: Rectangle {
            id: pill
            property string ident: ""
            property string label: ""
            property string symbol: ""
            property bool bold: false
            property real pad: 10
            property alias font: txt.font
            default property alias extra: row.data
            readonly property bool open: Shell.menuOwner === "bar:" + ident || (Shell.popup !== "menu" && Shell.menuOwner === ident && ident !== "")
            signal pressed()
            signal hovered()
            height: 24
            y: 3
            width: row.implicitWidth + 2 * pad
            radius: 7
            color: open || ma.pressed ? bar.pillActive : "transparent"
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 6
                Sym {
                    visible: pill.symbol !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.symbol
                    size: 17
                    fill: 1
                    color: bar.ink
                }
                Txt {
                    id: txt
                    visible: pill.label !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.label
                    color: bar.ink
                    font.weight: pill.bold ? Font.Bold : Font.Medium
                    font.features: { "tnum": 1 }
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: pill.pressed()
                // only for a pointer that really came here: opening a panel by keyboard makes a resting one "enter" again
                onEntered: { const x = mapToItem(null, mouseX, 0).x; if (Math.abs(x - bar.lastX) > 1) pill.hovered(); bar.lastX = x; }
                onPositionChanged: bar.lastX = mapToItem(null, mouseX, 0).x
            }
        }

        Item {
            id: content
            opacity: 1 - Shell.lockT
            anchors.fill: parent
            layer.enabled: !Prefs.menuBarBackground
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.barDarkText ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0, 0, 0, 0.45)
                shadowBlur: 0.4
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
                blurMax: 10
            }

            // ── left: Apple menu · app name · menus ──
            Row {
                id: left
                x: 8
                height: parent.height
                spacing: 0

                Pill {
                    id: logo
                    ident: "apple"
                    pad: 11
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\uf179"                // Apple glyph (Nerd Font)
                        font.family: Theme.mono
                        font.pixelSize: 17
                        color: bar.ink
                        topPadding: -1
                    }
                    onPressed: bar.menuFromBar && open ? Shell.closePopup() : bar.openMenu("apple", logo, Menus.items("apple"))
                    onHovered: if (bar.sliding && !open) bar.openMenu("apple", logo, Menus.items("apple"))
                }
                Pill {
                    id: appName
                    ident: "app"
                    label: Menus.appName
                    bold: true
                    onPressed: bar.menuFromBar && open ? Shell.closePopup() : bar.openMenu("app", appName, Menus.items("app"))
                    onHovered: if (bar.sliding && !open) bar.openMenu("app", appName, Menus.items("app"))
                }
                Repeater {
                    model: Menus.titles
                    Pill {
                        id: title
                        required property string modelData
                        ident: modelData
                        label: modelData
                        onPressed: bar.menuFromBar && open ? Shell.closePopup() : bar.openMenu(modelData, title, Menus.items(modelData))
                        onHovered: if (bar.sliding && !open) bar.openMenu(modelData, title, Menus.items(modelData))
                    }
                }
            }

            // ── right: tray · status · Control Center · Spotlight · clock ──
            Row {
                id: right
                anchors.right: parent.right
                anchors.rightMargin: 8
                height: parent.height
                spacing: 2

                Pill {
                    visible: Cap.recording
                    ident: "recording"
                    symbol: "stop_circle"
                    label: Cap.time
                    pad: 8
                    onPressed: Cap.stop()
                }
                Repeater {
                    model: Prefs.barTray ? SystemTray.items : []
                    Pill {
                        id: tray
                        required property SystemTrayItem modelData
                        ident: "tray:" + modelData.id
                        pad: 7
                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 16
                            source: tray.modelData.icon
                        }
                        onPressed: {
                            if (tray.modelData.hasMenu) {
                                const p = tray.mapToItem(null, 0, 0);
                                Shell.openTrayMenu("bar:" + ident, tray.modelData.menu, bar.modelData.x + p.x, Theme.barHeight + 3);
                            } else tray.modelData.activate();
                        }
                    }
                }
                Pill {
                    visible: Prefs.barMedia && Media.player !== null && Media.playing && !(Prefs.island && Prefs.islandMedia)
                    ident: "media"
                    symbol: "music_note"
                    pad: 8
                    onPressed: Shell.togglePopup("media", mapToItem(null, width / 2, 0).x + bar.modelData.x)
                    onHovered: if (bar.sliding && !open) pressed()
                }
                Pill {
                    visible: Prefs.barWeather && Weather.temp !== "--"
                    ident: "weather"
                    symbol: Weather.currentIcon
                    label: Weather.temp + "°"
                    pad: 8
                    onPressed: Shell.togglePopup("notifs", -1)
                }
                Pill {
                    visible: Prefs.barSound
                    ident: "sound"
                    symbol: Audio.icon
                    pad: 8
                    onPressed: Shell.togglePopup("sound", mapToItem(null, width / 2, 0).x + bar.modelData.x)
                    onHovered: if (bar.sliding && !open) pressed()
                }
                Pill {
                    visible: Prefs.barBluetooth && Bt.available
                    ident: "bluetooth"
                    symbol: Bt.on ? (Bt.connected.length ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
                    pad: 8
                    onPressed: Shell.togglePopup("bluetooth", mapToItem(null, width / 2, 0).x + bar.modelData.x)
                    onHovered: if (bar.sliding && !open) pressed()
                }
                Pill {
                    visible: Prefs.barNetwork
                    ident: "network"
                    symbol: Net.icon
                    pad: 8
                    onPressed: Shell.togglePopup("network", mapToItem(null, width / 2, 0).x + bar.modelData.x)
                    onHovered: if (bar.sliding && !open) pressed()
                }
                Pill {
                    visible: Prefs.barSpotlight
                    ident: "spotlight"
                    symbol: "search"
                    pad: 8
                    onPressed: Shell.toggleOverlay("spotlight")
                }
                Pill {
                    ident: "control"
                    symbol: "toggle_on"
                    pad: 8
                    onPressed: Shell.togglePopup("control", -1)
                    onHovered: if (bar.sliding && !open) pressed()
                }
                Pill {
                    id: clock
                    ident: "notifs"
                    property date now: new Date()
                    label: {
                        const d = Prefs.clockDate ? Qt.formatDate(now, Prefs.clockWeekday ? "ddd d MMM" : "d MMM") + "   "
                                : Prefs.clockWeekday ? Qt.formatDate(now, "ddd") + "   " : "";
                        const t = Prefs.clock24h ? Qt.formatTime(now, Prefs.clockSeconds ? "HH:mm:ss" : "HH:mm")
                                                 : Qt.formatTime(now, Prefs.clockSeconds ? "h:mm:ss AP" : "h:mm AP");
                        return d + t;
                    }
                    Timer {
                        interval: 1000; running: true; repeat: true
                        onTriggered: clock.now = new Date()
                    }
                    onPressed: Shell.togglePopup("notifs", -1)
                    onHovered: if (bar.sliding && !open) pressed()
                }
            }
        }
    }
}
