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
        readonly property bool sliding: menuFromBar || ["control", "notifs", "network", "bluetooth", "sound", "media", "focus"].includes(Shell.popup)
        readonly property color ink: Windows.split ? Theme.text : Theme.barText
        // over a full-screen Split View it waits above the screen until the pointer comes to the top edge
        property bool peek: false
        property real hideT: Windows.split && !peek && !(Shell.popup !== "" && !Shell.hudOn) ? 1 : 0
        Behavior on hideT { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        mask: Region { width: bar.width; height: bar.hideT > 0.5 ? 2 : Theme.barHeight }
        Item {
            anchors.fill: parent
            HoverHandler { id: over; onHoveredChanged: if (!Windows.split) bar.peek = false; else dwell.restart() }
            Timer { id: dwell; interval: over.hovered ? 130 : 350; onTriggered: bar.peek = over.hovered && Windows.split }
        }
        Rectangle { visible: Windows.split && bar.hideT < 1; width: parent.width; height: Theme.barHeight; y: -bar.hideT * height; color: Theme.dark ? Qt.rgba(0.13, 0.13, 0.15, 0.94) : Qt.rgba(0.95, 0.95, 0.96, 0.94) }
        readonly property color pillActive: Theme.barDarkText ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22)

        function openMenu(id: string, item: Item, items: var): void {
            const p = item.mapToItem(null, 0, 0);
            Shell.openMenu("bar:" + id, items, bar.modelData.x + p.x, Theme.barHeight + 3, false);
        }

        Glass {
            visible: Prefs.menuBarBackground && !Windows.split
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
            property bool mark: false
            readonly property bool open: mark || Shell.menuOwner === "bar:" + ident || (Shell.popup !== "menu" && Shell.menuOwner === ident && ident !== "")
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
            width: parent.width; height: parent.height
            y: -bar.hideT * height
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
                Repeater {
                    model: BarItems.order
                    Pill {
                        id: it
                        required property string modelData
                        readonly property string k: modelData
                        readonly property bool lit: k === "focus" ? Focus.on : k === "awake" ? Prefs.caffeine : k === "night" ? Prefs.nightShift : true
                        ident: k
                        pad: 8
                        opacity: lit ? 1 : 0.45
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        visible: Prefs[BarItems.defs[k].key] && (k === "media" ? Media.player !== null && Media.playing && !(Prefs.island && Prefs.islandMedia)
                               : k === "weather" ? Weather.temp !== "--" : k === "bluetooth" ? Bt.available : k === "shortcuts" ? Chains.bar.length > 0 : true)
                        symbol: k === "weather" ? Weather.currentIcon : k === "sound" ? Audio.icon : k === "network" ? Net.icon : k === "focus" ? Focus.icon
                              : k === "bluetooth" ? (Bt.on ? (Bt.connected.length ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled") : BarItems.defs[k].icon
                        label: k === "weather" ? Weather.temp + "°" : k === "load" ? Math.round(Stats.cpu * 100) + "%" : ""
                        mark: k === "sound" && Shell.hudOn
                        Connections {
                            target: it.k === "sound" ? Shell : null
                            function onHud(kind: string): void { Shell.hudX = it.visible ? it.mapToItem(null, it.width / 2, 0).x : -1; }
                        }
                        readonly property bool panel: ["media", "sound", "bluetooth", "network", "focus"].includes(k)
                        onPressed: {
                            if (panel) Shell.togglePopup(k, mapToItem(null, width / 2, 0).x + bar.modelData.x);
                            else if (k === "weather") Shell.togglePopup("notifs", -1);
                            else if (k === "spotlight") Shell.toggleOverlay("spotlight");
                            else if (k === "awake") Prefs.caffeine = !Prefs.caffeine;
                            else if (k === "night") Shell.setNightShift(!Prefs.nightShift);
                            else if (k === "dark") Prefs.dark = !Prefs.dark;
                            else if (k === "capture") Cap.show("");
                            else if (k === "shortcuts") Shell.openMenu("bar:shortcuts", Chains.menu, mapToItem(null, 0, 0).x + bar.modelData.x, Theme.barHeight + 3, false);
                            else if (k === "load") Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", "monitor"]);
                        }
                        onHovered: if (bar.sliding && !open && panel) pressed()
                        // Stats only measures while somebody looks
                        readonly property bool counts: k === "load" && visible
                        onCountsChanged: Stats.users += counts ? 1 : -1
                        Component.onDestruction: if (counts) Stats.users--
                    }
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
