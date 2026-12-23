import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets
import qs.settings

// System Settings: a real window (so Hyprland rounds it and its acrylic lens refracts what is behind
// the translucent sidebar). Floating inset glass sidebar with search and the user card; panes on the right.
Scope {
    id: root

    readonly property var sections: [
        { id: "network", title: "Network", sym: "lan", color: "#0a84ff", keys: "wifi ethernet internet vpn firewall ports security" },
        { id: "bluetooth", title: "Bluetooth", sym: "bluetooth", color: "#0a84ff", keys: "devices headphones pair" },
        { sep: true },
        { id: "notifications", title: "Notifications", sym: "notifications", color: "#ff3b30", keys: "banners previews" },
        { id: "focus", title: "Focus", sym: "dark_mode", color: "#5e5ce6", keys: "do not disturb dnd work sleep gaming schedule silence" },
        { id: "screentime", title: "Screen Time", sym: "hourglass_top", color: "#5e5ce6", keys: "usage limits downtime apps hours wellbeing break" },
        { id: "sound", title: "Sound", sym: "volume_up", color: "#ff2d55", keys: "volume output input microphone speakers" },
        { sep: true },
        { id: "accessibility", title: "Accessibility", sym: "accessibility_new", color: "#0a84ff", keys: "background sounds rain ocean noise zoom magnify pointer cursor size contrast colour color filter blind invert grayscale sticky keys speak voice read aloud motion transparency" },
        { id: "appearance", title: "Appearance", sym: "contrast", color: "#3a3a3c", keys: "dark light accent colour liquid glass transparency refraction blur motion" },
        { id: "desktop", title: "Desktop & Dock", sym: "dock_to_bottom", color: "#3a3a3c", keys: "dock windows tiling titlebars corners gaps shadows animation hot corners focus" },
        { id: "widgets", title: "Widgets & Island", sym: "widgets", color: "#ff9f0a", keys: "desktop widgets dynamic island timer music" },
        { id: "apps", title: "Apps", sym: "apps", color: "#0a84ff", keys: "names rename ios dock pin keep icons" },
        { id: "region", title: "Language, Date & Time", sym: "language", color: "#0a84ff", keys: "language region time zone date clock format week temperature celsius fahrenheit ntp" },
        { id: "users", title: "Users", sym: "group", color: "#8e8e93", keys: "users groups accounts password picture avatar name administrator" },
        { id: "defaults", title: "Login & Default Apps", sym: "login", color: "#8e8e93", keys: "startup autostart open at login items default browser mail pdf video music opens with" },
        { id: "menubar", title: "Menu Bar", sym: "top_panel_open", color: "#3a3a3c", keys: "clock date items tray" },
        { id: "displays", title: "Displays", sym: "desktop_windows", color: "#0a84ff", keys: "night shift resolution monitor" },
        { id: "wallpaper", title: "Wallpaper", sym: "wallpaper", color: "#32ade6", keys: "background picture clock depth dynamic video live time" },
        { id: "saver", title: "Screen Saver", sym: "nights_stay", color: "#5e5ce6", keys: "screensaver idle drops silk photos flip clock" },
        { id: "clock", title: "Clock", sym: "schedule", color: "#5e5ce6", keys: "face digital time font digits tall wide flip seconds date position lock screen" },
        { id: "spotlight", title: "Spotlight", sym: "search", color: "#8e8e93", keys: "search engine calculator files" },
        { sep: true },
        { id: "lock", title: "Lock Screen", sym: "lock", color: "#1c1c1e", keys: "idle sleep screen saver display off" },
        { id: "keyboard", title: "Keyboard", sym: "keyboard", color: "#8e8e93", keys: "text replacement shortcuts layout repeat" },
        { id: "mouse", title: "Mouse & Trackpad", sym: "mouse", color: "#8e8e93", keys: "pointer scrolling tap gestures" },
        { sep: true },
        { id: "update", title: "Software Update", sym: "deployed_code_update", color: "#8e8e93", keys: "system update upgrade packages pacman garuda version kernel" },
        { id: "timemachine", title: "Time Machine", sym: "history", color: "#12a67c", keys: "backup back up restore disk snapshot lost deleted files" },
        { id: "general", title: "About", sym: "info", color: "#8e8e93", keys: "system computer info reset" }
    ]
    readonly property var panes: ({
        network: paneNetwork, bluetooth: paneBluetooth, notifications: paneNotifications, sound: paneSound, appearance: paneAppearance,
        desktop: paneDesktop, menubar: paneMenuBar, widgets: paneWidgets, apps: paneApps, displays: paneDisplays, wallpaper: paneWallpaper, saver: paneSaver, focus: paneFocus, screentime: paneScreenTime, timemachine: paneTimeMachine, clock: paneClock, spotlight: paneSpotlight,
        lock: paneLock, defaults: paneDefaults, region: paneRegion, users: paneUsers, accessibility: paneAccessibility, keyboard: paneKeyboard, mouse: paneMouse, update: paneUpdate, general: paneAbout
    })
    Component { id: paneNetwork; PaneNetwork {} }
    Component { id: paneBluetooth; PaneBluetooth {} }
    Component { id: paneNotifications; PaneNotifications {} }
    Component { id: paneSound; PaneSound {} }
    Component { id: paneAppearance; PaneAppearance {} }
    Component { id: paneDesktop; PaneDesktop {} }
    Component { id: paneMenuBar; PaneMenuBar {} }
    Component { id: paneWidgets; PaneWidgets {} }
    Component { id: paneApps; PaneApps {} }
    Component { id: paneDisplays; PaneDisplays {} }
    Component { id: paneFocus; PaneFocus {} }
    Component { id: paneScreenTime; PaneScreenTime {} }
    Component { id: paneTimeMachine; PaneTimeMachine {} }
    Component { id: paneSaver; PaneSaver {} }
    Component { id: paneWallpaper; PaneWallpaper {} }
    Component { id: paneClock; PaneClock {} }
    Component { id: paneSpotlight; PaneSpotlight {} }
    Component { id: paneLock; PaneLock {} }
    Component { id: paneKeyboard; PaneKeyboard {} }
    Component { id: paneAccessibility; PaneAccessibility {} }
    Component { id: paneRegion; PaneRegion {} }
    Component { id: paneUsers; PaneUsers {} }
    Component { id: paneDefaults; PaneDefaults {} }
    Component { id: paneMouse; PaneMouse {} }
    Component { id: paneUpdate; PaneUpdate {} }
    Component { id: paneAbout; PaneAbout {} }

    LazyLoader {
        active: Shell.settingsOpen

        FloatingWindow {
            id: win
            title: "System Settings"
            visible: true
            implicitWidth: 860
            implicitHeight: 600
            minimumSize: Qt.size(720, 460)
            color: "transparent"
            onVisibleChanged: if (!visible) Shell.settingsOpen = false

            property string pane: root.panes[Shell.settingsPane] ? Shell.settingsPane : "appearance"
            property string filter: ""
            readonly property var shown: root.sections.filter(s => s.sep ? filter === "" : (filter === "" || (s.title + " " + s.keys).toLowerCase().includes(filter.toLowerCase())))
            readonly property var cur: root.sections.find(s => s.id === pane) ?? root.sections.find(s => s.id === "appearance")

            // window body: translucent so the compositor's glass shows through the sidebar
            Rectangle {
                anchors.fill: parent
                color: Theme.window
            }

            // ── sidebar: floating inset glass ──
            Rectangle {
                id: side
                x: 8; y: 8
                width: 233; height: parent.height - 16
                radius: Theme.radiusWindow - 8
                color: "transparent"
                ControlGlass { knobR_: Qt.rect(0, 0, side.width, side.height); radius: side.radius; color: Theme.side; rim: 1.15 }

                MouseArea { anchors.left: parent.left; anchors.right: parent.right; height: 44; onPressed: win.startSystemMove() }

                // traffic lights
                Lights {
                    x: 11; y: 11; z: 2
                    active: win.active ?? true
                    onHit: i => { if (i === 0) Shell.settingsOpen = false; else if (i === 1) Shell.hypr("MAC.minimize()"); else Shell.hypr("MAC.zoom()"); }
                }

                // search
                Rectangle {
                    id: search
                    x: 10; y: 42
                    width: parent.width - 20; height: 28; radius: 14
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
                    Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 16; color: Theme.text2 }
                    TextInput {
                        id: q
                        x: 31; width: parent.width - 42
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: Theme.font; font.pixelSize: Theme.textMd
                        color: Theme.text
                        clip: true
                        onTextChanged: { win.filter = text; if (win.shown.length && !win.shown.some(s => s.id === win.pane)) win.pane = win.shown.find(s => !s.sep)?.id ?? win.pane; }
                        Keys.onEscapePressed: text = ""
                        Txt { anchors.fill: parent; visible: q.text === ""; text: "Search"; color: Theme.text3 }
                    }
                }

                Flickable {
                    x: 0; y: search.y + search.height + 10
                    width: parent.width; height: parent.height - y - 8
                    contentHeight: sideCol.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: sideCol
                        x: 8; width: parent.width - 16
                        layer.enabled: true
                        layer.effect: SideLens {
                            tint: Theme.accent
                            goal: {
                                let y = win.filter === "" ? 60 : 0;
                                for (const s of win.shown) { if (s.id === win.pane) return Qt.rect(0, y, sideCol.width, 30); y += s.sep ? 14 : 30; }
                                return Qt.rect(0, 0, 0, 0);
                            }
                        }
                        // user card
                        Rectangle {
                            visible: win.filter === ""
                            width: parent.width; height: 54; radius: 8
                            color: "transparent"
                            Row {
                                x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                ClippingRectangle {
                                    width: 38; height: 38; radius: 19
                                    color: Theme.accent
                                    Image { anchors.fill: parent; cache: false; source: Sys.avatarUrl; sourceSize: Qt.size(76, 76); fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                                    Txt { anchors.centerIn: parent; visible: parent.children[0].status !== Image.Ready; text: (Sys.userName[0] ?? "?").toUpperCase(); color: "white"; font.weight: Font.Bold; font.pixelSize: 17 }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    Txt { text: Sys.userName; font.weight: Font.DemiBold }
                                    Txt { text: Sys.host; color: Theme.text2; font.pixelSize: Theme.textSm }
                                }
                            }
                        }
                        Item { visible: win.filter === ""; width: 1; height: 6 }
                        Repeater {
                            model: win.shown
                            Item {
                                id: entry
                                required property var modelData
                                width: sideCol.width
                                height: modelData.sep ? 14 : 30
                                Rectangle {
                                    visible: !entry.modelData.sep
                                    anchors.fill: parent
                                    radius: 7
                                    color: win.pane !== entry.modelData.id && em.containsMouse ? Theme.fill : "transparent"
                                }
                                Row {
                                    visible: !entry.modelData.sep
                                    x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                                    Rectangle {
                                        width: 22; height: 22; radius: 6
                                        color: entry.modelData.color ?? "gray"
                                        border.width: win.pane === entry.modelData.id ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.5)
                                        Sym { anchors.centerIn: parent; text: entry.modelData.sym ?? ""; size: 15; fill: 1; color: "white" }
                                    }
                                    Txt {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: entry.modelData.title ?? ""
                                        color: win.pane === entry.modelData.id ? Theme.accentInk : Theme.text
                                    }
                                }
                                MouseArea {
                                    id: em
                                    enabled: !entry.modelData.sep
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: win.pane = entry.modelData.id
                                }
                            }
                        }
                    }
                }
            }

            // ── content ──
            Item {
                id: content
                anchors.left: side.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom

                MouseArea { anchors.left: parent.left; anchors.right: parent.right; height: 52; onPressed: win.startSystemMove() }
                Txt {
                    x: 24; y: 0; height: 52
                    text: win.cur.title
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }
                Rectangle { y: 52; width: parent.width; height: 1; color: Theme.separator; opacity: flick.contentY > 2 ? 1 : 0 }

                Flickable {
                    id: flick
                    y: 53
                    width: parent.width; height: parent.height - y
                    contentHeight: loader.height + 40
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Loader {
                        id: loader
                        x: Math.max(24, (parent.width - width) / 2)
                        y: 8
                        width: Math.min(560, flick.width - 48)
                        sourceComponent: root.panes[win.pane]
                        onSourceComponentChanged: flick.contentY = 0
                    }
                }
            }
        }
    }

    // About This Computer (Apple menu): a compact window
    LazyLoader {
        active: Shell.aboutOpen
        FloatingWindow {
            title: "About This Computer"
            visible: true
            implicitWidth: 300
            implicitHeight: 440
            color: Theme.dark ? Qt.rgba(0.11, 0.11, 0.125, 0.9) : Qt.rgba(0.96, 0.96, 0.97, 0.92)
            onVisibleChanged: if (!visible) Shell.aboutOpen = false
            Row {
                x: 12; y: 12; spacing: 9; z: 2
                Lights { onHit: i => { if (i === 0) Shell.aboutOpen = false; } }
                Rectangle { width: 14; height: 14; radius: 7; color: Theme.dark ? "#4a4a4e" : "#d0d0d4" }
                Rectangle { width: 14; height: 14; radius: 7; color: Theme.dark ? "#4a4a4e" : "#d0d0d4" }
            }
            MouseArea { width: parent.width; height: 40; onPressed: parent.startSystemMove() }
            Column {
                x: 20; y: 30
                width: parent.width - 40
                spacing: 6
                PaneAbout { width: parent.width; compact: true }
            }
        }
    }
}
