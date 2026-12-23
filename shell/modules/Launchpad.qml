import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Launchpad, laid out like the iPad's App Library: a search field, groups (made from what the apps say they are), the apps
// you open most on a glass tray, then every app in pages. All icons sit on the same rounded tile (widgets/AppIcon.qml).
// Type to filter · ←/→ or scroll to change page · ⇥ next group · ↩ opens the first match · ⎋ clears / closes.
PanelWindow {
    id: lp
    readonly property bool open: Shell.overlay === "launchpad"
    screen: Shell.screen
    // Stays mapped, transparent and click-through, with its icons already on the graphics card: opening is only the
    // animation. Gone while something is fullscreen, so games and films keep their direct path to the screen.
    visible: open || progress > 0.001 || built && !Windows.fullscreen
    property bool warm: false                 // the first frames after building draw everything once, invisibly
    onBuiltChanged: if (built) warm = true
    Timer { interval: 1500; running: lp.warm; onTriggered: lp.warm = false }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-over"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: open ? null : noInput          // while it fades out, clicks already go to the desktop
    Region { id: noInput }
    anchors { top: true; bottom: true; left: true; right: true }
    // overhang the screen so the acrylic lens (drawn at the surface edge) is off-screen
    readonly property int bleed: 48
    margins { top: -bleed; bottom: -bleed; left: -bleed; right: -bleed }
    color: "transparent"

    readonly property int cols: 7
    readonly property int rows: tray ? 4 : 5
    readonly property bool tray: filter === "" && group === "" && often.length > 3      // the glass tray with the most used apps
    readonly property var often: { const n = Prefs.launches; return Apps.list.filter(e => n[e.id] > 0).sort((a, b) => n[b.id] - n[a.id]).slice(0, cols); }
    property string group: ""
    readonly property var kinds: [["Internet", ["Network", "WebBrowser", "Email", "InstantMessaging", "Chat"]], ["Creativity", ["Graphics", "AudioVideo", "Audio", "Video", "Photography"]],
        ["Productivity", ["Office", "Calendar", "TextEditor", "Education", "Science"]], ["Games", ["Game"]], ["Developer", ["Development", "IDE"]], ["Utilities", ["Utility", "FileTools", "FileManager", "Archiving"]], ["System", ["System", "Settings"]]]
    function kindOf(e): string { const c = e.categories ?? []; for (const [n, l] of kinds) if (l.some(x => c.includes(x))) return n; return "Utilities"; }
    readonly property var groups: ["", ...kinds.map(k => k[0]).filter(n => Apps.list.some(e => kindOf(e) === n))]
    function nextGroup(d: int): void { group = groups[(groups.indexOf(group) + d + groups.length) % groups.length]; }
    onGroupChanged: { page = 0; sel = 0; }
    readonly property int perPage: cols * rows
    readonly property real gridW: Math.min((width - 2 * bleed) * 0.76, 1330)
    readonly property real cellW: gridW / cols
    readonly property real cellH: Math.min(144, (height - 2 * bleed - (tray ? 432 : 290)) / rows)
    readonly property int iconSize: Math.round(Math.min(88, cellW * 0.52, cellH - 50))
    property string filter: ""
    property int page: 0
    property int sel: 0
    readonly property var apps: filter ? Apps.search(filter, 70) : group ? Apps.list.filter(e => kindOf(e) === group) : Apps.list
    readonly property int pages: Math.max(1, Math.ceil(apps.length / perPage))
    // the grid (some 170 vector icons) is built a moment after login, in the background, so it never delays the desktop
    property bool built: false
    Timer { interval: 2500; running: true; onTriggered: lp.built = true }
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Prefs.reduceMotion ? 80 : lp.open ? 460 : 220; easing.type: lp.open ? Easing.OutQuart : Easing.OutCubic } }

    onOpenChanged: if (open) { built = true; search.text = ""; group = ""; page = 0; sel = 0; search.forceActiveFocus(); }
    onFilterChanged: { page = 0; sel = 0; }
    function go(p) { page = Math.max(0, Math.min(pages - 1, p)); }
    function launch(e, from) {
        if (from) { const p = from.mapToItem(null, from.width / 2, from.height / 2); Genie.openFrom(e.id, p.x - bleed + (screen?.x ?? 0), p.y - bleed + (screen?.y ?? 0)); }
        Shell.closeAll(); Apps.launch(e);
    }

    // drag an app to the bottom edge = keep it in the Dock, at the place where it is dropped
    property string dragId: ""
    property bool dropped: false
    property real dragX: 0
    property real dragY: 0
    readonly property bool overDock: dragId !== "" && dragY > height - bleed - Prefs.dockSize * 1.9
    function drop() {
        if (overDock) {
            const slot = Prefs.dockSize * 1.1, n = Prefs.dockPinned.length, left = width / 2 - (n + 1.3) * slot / 2;
            const id = dragId;
            Prefs.pin(id);
            Prefs.movePinned(id, Math.round((dragX - left - slot / 2) / slot));
        }
        dragId = "";
    }
    function menuFor(e, p) {
        const pinned = Prefs.dockPinned.includes(e.id);
        Shell.openMenuOver("launchpad", [
            { text: "Open", action: () => Apps.launch(e) },
            { sep: true },
            { text: pinned ? "Remove from Dock" : "Keep in Dock", action: () => pinned ? Prefs.unpin(e.id) : Prefs.pin(e.id) },
            { text: "Rename…", action: () => { Shell.settingsFind = Apps.label(e); Shell.openSettings("apps"); } }
        ], p.x - bleed, p.y - bleed);
    }

    property var backdrop: Backdrop { shown: lp.open; wash: Theme.dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.08) }
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.popup ? Shell.closePopup() : Shell.closeAll()
        onWheel: w => {
            if (wheelLock.running) return;
            const d = Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y) ? -w.angleDelta.x : -w.angleDelta.y;
            if (Math.abs(d) < 30) return;
            lp.go(lp.page + (d > 0 ? 1 : -1));
            wheelLock.restart();
        }
    }
    Timer { id: wheelLock; interval: 350 }

    Item {
        anchors.fill: parent
        anchors.margins: lp.bleed
        opacity: lp.warm ? Math.max(0.004, lp.progress) : Math.min(1, lp.progress * 1.5)
        scale: 1.10 - 0.10 * lp.progress

        // search
        component Pane: Rectangle {              // clear glass on the frosted backdrop: light from above, a bright edge
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.42)
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.75)
            Rectangle {
                anchors.fill: parent; anchors.margins: 1; radius: parent.radius - 1
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, Theme.dark ? 0.13 : 0.35) }
                    GradientStop { position: 0.45; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, Theme.dark ? 0.04 : 0.12) }
                }
            }
        }
        Pane {
            id: searchBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40
            width: lp.filter ? 420 : 340; height: 42
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            radius: height / 2
            Sym { x: 15; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 20; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.7) : Theme.text2 }
            Txt { x: 43; anchors.verticalCenter: parent.verticalCenter; visible: search.text === ""; text: "Search Apps"; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.6) : Theme.text2; font.pixelSize: 15 }
            TextInput {
                id: search
                anchors.fill: parent
                anchors.leftMargin: 43
                anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.font
                font.pixelSize: 15
                color: Theme.text
                clip: true
                onTextChanged: lp.filter = text
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (text) text = ""; else Shell.closeAll(); }
                    else if (e.key === Qt.Key_Tab) lp.nextGroup(1);
                    else if (e.key === Qt.Key_Backtab) lp.nextGroup(-1);
                    else if (e.key === Qt.Key_Right && !text) lp.go(lp.page + 1);
                    else if (e.key === Qt.Key_Left && !text) lp.go(lp.page - 1);
                    else if (e.key === Qt.Key_Right) lp.sel = Math.min(lp.apps.length - 1, lp.sel + 1);
                    else if (e.key === Qt.Key_Left) lp.sel = Math.max(0, lp.sel - 1);
                    else if (e.key === Qt.Key_Down) lp.sel = Math.min(lp.apps.length - 1, lp.sel + lp.cols);
                    else if (e.key === Qt.Key_Up) lp.sel = Math.max(0, lp.sel - lp.cols);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (lp.apps[lp.sel]) lp.launch(lp.apps[lp.sel]); }
                    else return;
                    e.accepted = true;
                }
            }
        }

        // groups
        Row {
            id: chips
            anchors.horizontalCenter: parent.horizontalCenter
            y: 98
            spacing: 8
            opacity: lp.filter ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Repeater {
                model: lp.groups
                Pane {
                    id: chip
                    required property string modelData
                    readonly property bool on: lp.group === modelData
                    width: ct.implicitWidth + 30; height: 32; radius: 16
                    color: on ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.78)) : chm.containsMouse ? Qt.rgba(1, 1, 1, Theme.dark ? 0.18 : 0.6) : (Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.36))
                    Behavior on color { ColorAnimation { duration: 180 } }
                    scale: chm.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Txt { id: ct; anchors.centerIn: parent; text: chip.modelData || "All Apps"; font.pixelSize: 13; font.weight: Font.DemiBold; color: chip.on ? (Theme.dark ? "#1c1c1e" : "white") : Theme.dark ? "white" : Qt.rgba(0, 0, 0, 0.8) }
                    MouseArea { id: chm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lp.group = chip.modelData }
                }
            }
        }

        // the most used apps on their tray
        Pane {
            id: trayBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: 150
            width: lp.gridW + 24; height: lp.iconSize + 62; radius: 34
            opacity: lp.tray ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Row {
                x: 12
                Repeater {
                    model: lp.built ? lp.often : []
                    Tile { row: -1 }
                }
            }
        }

        component Tile: Item {
            id: app
            required property var modelData
            required property int index
            property int row: Math.floor(index / lp.cols)
            property int gi: -1                     // place in the search result
            readonly property int col: index % lp.cols
            width: lp.cellW
            height: row < 0 ? lp.iconSize + 62 : lp.cellH
            // the icons arrive from the middle outwards
            readonly property real late: Math.min(1, Math.hypot(col - (lp.cols - 1) / 2, (row - 1.5) * 1.1) / 4)
            readonly property real t: Prefs.reduceMotion ? 1 : Math.max(0, Math.min(1, lp.progress * 1.45 - late * 0.45))
            Rectangle {
                visible: lp.filter !== "" && lp.sel === app.gi
                anchors.centerIn: icon
                width: lp.iconSize + 22; height: lp.iconSize + 22
                radius: 26
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)
            }
            AppIcon {
                id: icon
                anchors.horizontalCenter: parent.horizontalCenter
                y: app.row < 0 ? 13 : 8
                size: lp.iconSize
                source: Apps.icon(app.modelData.id)
                opacity: ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                property real touch: ma.pressed ? 0.88 : ma.containsMouse && lp.open ? 1.09 : 1
                Behavior on touch { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                scale: touch * (0.72 + 0.28 * app.t)
            }
            Txt {
                id: name
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: icon.bottom
                anchors.topMargin: 5
                width: lp.cellW - 12
                horizontalAlignment: Text.AlignHCenter
                text: Apps.label(app.modelData)
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Theme.dark ? "white" : Qt.rgba(0, 0, 0, 0.85)
                opacity: app.t
            }
            Rectangle {                             // running
                visible: Windows.apps.includes(app.modelData.id)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: name.bottom; anchors.topMargin: 3
                width: 5; height: 5; radius: 2.5
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.6)
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                anchors.margins: 6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                preventStealing: true
                onClicked: m => {
                    if (lp.dragId !== "" || lp.dropped) return;
                    if (m.button === Qt.RightButton) lp.menuFor(app.modelData, mapToItem(null, m.x, m.y));
                    else if (Shell.popup) Shell.closePopup();
                    else lp.launch(app.modelData, icon);
                }
                property point from
                onPressed: m => { from = Qt.point(m.x, m.y); lp.dropped = false; }
                onPositionChanged: m => {
                    if (!(m.buttons & Qt.LeftButton)) return;
                    if (lp.dragId === "" && Math.hypot(m.x - from.x, m.y - from.y) < 10) return;
                    const p = mapToItem(null, m.x, m.y);
                    lp.dragX = p.x; lp.dragY = p.y; lp.dragId = app.modelData.id;
                }
                onReleased: { if (lp.dragId !== "") { lp.drop(); lp.dropped = true; } }
                onCanceled: lp.dragId = ""
            }
        }

        // pages
        Item {
            id: viewport
            anchors.horizontalCenter: parent.horizontalCenter
            y: lp.tray ? trayBox.y + trayBox.height + 18 : lp.filter ? 116 : 152
            Behavior on y { enabled: lp.open; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            width: lp.gridW
            height: lp.rows * lp.cellH
            clip: false

            Row {
                id: strip
                x: -lp.page * (lp.width - 2 * lp.bleed)
                Behavior on x { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                spacing: lp.width - 2 * lp.bleed - lp.gridW

                Repeater {
                    model: lp.built ? lp.pages : 0
                    Grid {
                        id: pageGrid
                        required property int index
                        columns: lp.cols
                        width: lp.gridW
                        Repeater {
                            model: lp.apps.slice(pageGrid.index * lp.perPage, (pageGrid.index + 1) * lp.perPage)
                            Tile { gi: pageGrid.index * lp.perPage + index }
                        }
                    }
                }
            }
        }

        // drop target + the icon under the pointer
        Rectangle {
            visible: lp.dragId !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 6
            width: Math.min(parent.width - 40, (Prefs.dockPinned.length + 2) * Prefs.dockSize * 1.1); height: Prefs.dockSize * 1.32; radius: height * 0.42
            color: lp.overDock ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12)
            border.width: 1.5; border.color: Qt.rgba(1, 1, 1, lp.overDock ? 0.8 : 0.35)
            Txt { anchors.centerIn: parent; text: lp.overDock ? "Release to keep in the Dock" : "Drag here to keep in the Dock"; color: "white"; font.weight: Font.DemiBold }
        }
        AppIcon {
            z: 50
            visible: lp.dragId !== ""
            size: lp.iconSize
            scale: 1.08
            x: lp.dragX - lp.bleed - width / 2; y: lp.dragY - lp.bleed - height / 2
            source: lp.dragId ? Apps.icon(lp.dragId) : ""
        }

        // nothing found
        Txt { visible: lp.filter !== "" && lp.apps.length === 0; anchors.horizontalCenter: parent.horizontalCenter; y: 300; text: "No app called “" + lp.filter + "”"; font.pixelSize: 17; color: Theme.text2 }

        // page dots, on a small capsule
        Pane {
            visible: lp.pages > 1
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - 66
            width: dots.width + 26; height: 26; radius: 13
            Row {
                id: dots
                anchors.centerIn: parent
                spacing: 9
                Repeater {
                    model: lp.pages
                    Rectangle {
                        id: dot
                        required property int index
                        readonly property bool on: lp.page === index
                        width: on ? 20 : 8; height: 8; radius: 4
                        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        color: on ? (Theme.dark ? "white" : Qt.rgba(0, 0, 0, 0.75)) : (Theme.dark ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0, 0, 0, 0.22))
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: lp.go(dot.index) }
                    }
                }
            }
        }
    }
}
