import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Launchpad: full-screen frosted backdrop, search, paged 7×5 grid of apps, page dots.
// Type to filter · ←/→ or scroll to change page · ↩ opens the first match · ⎋ clears / closes.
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
    WlrLayershell.namespace: "macos-full:r0:c0"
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
    readonly property int rows: 5
    readonly property int perPage: cols * rows
    readonly property real gridW: Math.min((width - 2 * bleed) * 0.74, 1240)
    readonly property real cellW: gridW / cols
    readonly property real cellH: Math.min(136, (height - 2 * bleed - 260) / rows)
    readonly property int iconSize: Math.round(Math.min(84, cellW * 0.5))
    property string filter: ""
    property int page: 0
    property int sel: 0
    readonly property var apps: filter ? Apps.search(filter, 70) : Apps.list
    readonly property int pages: Math.max(1, Math.ceil(apps.length / perPage))
    // the grid (some 170 vector icons) is built a moment after login, in the background, so it never delays the desktop
    property bool built: false
    Timer { interval: 2500; running: true; onTriggered: lp.built = true }
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Prefs.reduceMotion ? 80 : 190; easing.type: Easing.OutCubic } }

    onOpenChanged: if (open) { built = true; search.text = ""; page = 0; sel = 0; search.forceActiveFocus(); }
    onFilterChanged: { page = 0; sel = 0; }
    function go(p) { page = Math.max(0, Math.min(pages - 1, p)); }
    function launch(e) { Shell.closeAll(); Apps.launch(e); }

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

    Rectangle {
        anchors.fill: parent
        visible: lp.progress > 0.001
        opacity: Math.min(1, lp.progress * 4)
        // barely-there wash: only there so the compositor blurs the backdrop (ignore_alpha 0.01)
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.08)
    }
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
        opacity: lp.warm ? Math.max(0.004, lp.progress) : lp.progress
        scale: 1.06 - 0.06 * lp.progress

        // search
        Rectangle {
            id: searchBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: 54
            width: 260; height: 34
            radius: 10
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.45)
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.06)
            Row {
                anchors.centerIn: search.text === "" ? parent : undefined
                x: search.text === "" ? 0 : 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: search.text === ""
                Sym { anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 17; color: Theme.text2 }
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "Search"; color: Theme.text2; font.pixelSize: Theme.textMd }
            }
            TextInput {
                id: search
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.font
                font.pixelSize: Theme.textMd
                color: Theme.text
                clip: true
                onTextChanged: lp.filter = text
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (text) text = ""; else Shell.closeAll(); }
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

        // pages
        Item {
            id: viewport
            anchors.horizontalCenter: parent.horizontalCenter
            y: 130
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
                            Item {
                                id: app
                                required property var modelData
                                required property int index
                                readonly property int gi: pageGrid.index * lp.perPage + index
                                width: lp.cellW
                                height: lp.cellH
                                Rectangle {
                                    visible: lp.filter !== "" && lp.sel === app.gi
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 4
                                    width: lp.iconSize + 20; height: lp.iconSize + 20
                                    radius: 20
                                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.08)
                                }
                                IconImage {
                                    id: icon
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 14
                                    implicitSize: lp.iconSize
                                    source: Apps.icon(app.modelData.id)
                                    mipmap: true
                                    asynchronous: true
                                    opacity: status === Image.Ready ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    scale: ma.pressed ? 0.9 : 1
                                    Behavior on scale { NumberAnimation { duration: 120 } }
                                }
                                Txt {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: icon.bottom
                                    anchors.topMargin: 10
                                    width: lp.cellW - 16
                                    horizontalAlignment: Text.AlignHCenter
                                    text: Apps.label(app.modelData)
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: Theme.dark ? "white" : Qt.rgba(0, 0, 0, 0.85)
                                    style: Text.Raised
                                    styleColor: Theme.dark ? Qt.rgba(0, 0, 0, 0.35) : "transparent"
                                }
                                MouseArea {
                                    id: ma
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    preventStealing: true
                                    onClicked: m => {
                                        if (lp.dragId !== "" || lp.dropped) return;
                                        if (m.button === Qt.RightButton) lp.menuFor(app.modelData, mapToItem(null, m.x, m.y));
                                        else if (Shell.popup) Shell.closePopup();
                                        else lp.launch(app.modelData);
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
        IconImage {
            z: 50
            visible: lp.dragId !== ""
            implicitSize: lp.iconSize
            x: lp.dragX - lp.bleed - width / 2; y: lp.dragY - lp.bleed - height / 2
            source: lp.dragId ? Apps.icon(lp.dragId) : ""
            opacity: 0.92
        }

        // page dots
        Row {
            visible: lp.pages > 1
            anchors.horizontalCenter: parent.horizontalCenter
            y: viewport.y + viewport.height + 24
            spacing: 10
            Repeater {
                model: lp.pages
                Rectangle {
                    required property int index
                    width: 8; height: 8; radius: 4
                    color: lp.page === index ? (Theme.dark ? "white" : Qt.rgba(0, 0, 0, 0.75)) : (Theme.dark ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(0, 0, 0, 0.2))
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: lp.go(index) }
                }
            }
        }
    }
}
