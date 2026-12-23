import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// The shelf on the screen: comes out of the top edge under the island. Drop things on it, drag them out again.
GlassHost {
    id: sh
    readonly property var items: Shelf.items
    readonly property real tile: 92
    readonly property real wide: Math.max(300, Math.min(9, items.length) * (tile + 8) + 24)
    name: "shelf"; uid: 31
    keys: WlrKeyboardFocus.None
    origin: 0.5
    radius: Theme.radiusPanel
    shown: Shelf.open && Shell.lockT < 0.05
    want: Qt.rect(Math.round(((screen?.width ?? 1920) - wide) / 2), Theme.barHeight + 22, wide, items.length ? 176 : 112)
    tint: drop.containsDrag ? Qt.alpha(Theme.accent, 0.22) : Theme.glassThick
    Behavior on tint { ColorAnimation { duration: 140 } }

    // put away by itself; the island keeps it one click away
    Timer { interval: 4500; running: sh.shown && !Shelf.carrying && !Shelf.taking && !over.hovered && sh.items.length > 0; onTriggered: Shelf.open = false }
    HoverHandler { id: over }
    DropArea {
        id: drop
        anchors.fill: parent
        onEntered: d => { if (Shelf.taking) d.accepted = false; }
        onDropped: d => { Shelf.take(d); d.accept(Qt.CopyAction); Shelf.carrying = false; }
    }

    Column {
        visible: sh.items.length === 0
        anchors.centerIn: parent
        spacing: 6
        Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "move_to_inbox"; size: 34; fill: drop.containsDrag ? 1 : 0; color: drop.containsDrag ? Theme.accent : Theme.text }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: drop.containsDrag ? "Let go to keep it here" : "Drop here, pick it up later"; font.weight: Font.Medium }
    }
    Item {
        visible: sh.items.length > 0
        anchors.fill: parent
        Txt { x: 16; y: 12; text: sh.items.length === 1 ? "1 item" : sh.items.length + " items"; font.weight: Font.DemiBold; color: Theme.text2 }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 7; spacing: 4
            component B: Rectangle {
                id: b
                property string icon
                property string tip
                signal hit
                width: 26; height: 26; radius: 13; color: bm.containsMouse ? Theme.fill : "transparent"
                Sym { anchors.centerIn: parent; text: b.icon; size: 18; color: Theme.text }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() }
            }
            B { icon: "content_copy"; onHit: { const m = Shelf.mime(sh.items); Quickshell.execDetached(m["text/uri-list"] ? ["wl-copy", "--type", "text/uri-list", m["text/uri-list"]] : ["wl-copy", m["text/plain"]]); Shell.islandEvent("content_copy", "Copied", sh.items.length + (sh.items.length === 1 ? " item" : " items"), "white"); } }
            B { icon: "delete_sweep"; onHit: Shelf.clear() }
            B { icon: "keyboard_arrow_up"; onHit: Shelf.open = false }
        }
        ListView {
            id: lv
            x: 12; y: 40
            width: parent.width - 24; height: 124
            orientation: ListView.Horizontal
            spacing: 8
            clip: true
            interactive: contentWidth > width
            model: sh.items
            delegate: Item {
                id: it
                required property var modelData
                width: sh.tile; height: 120
                Rectangle { anchors.fill: parent; radius: 12; color: im.containsMouse ? Theme.fill : "transparent" }
                Item {
                    id: pic
                    x: 8; y: 8; width: 76; height: 64
                    ClippingRectangle {
                        anchors.fill: parent; visible: it.modelData.pic; radius: 8; color: Theme.fill
                        Image { anchors.fill: parent; source: it.modelData.pic ? it.modelData.url : ""; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Rectangle {
                        anchors.fill: parent; visible: it.modelData.kind === "text"; radius: 8; color: "#fff3b0"
                        Txt { anchors.fill: parent; anchors.margins: 6; text: it.modelData.text; textFormat: Text.PlainText; font.pixelSize: 9; color: "#3a3000"; wrapMode: Text.Wrap; maximumLineCount: 5 }
                    }
                    IconImage {
                        anchors.centerIn: parent; implicitSize: 60; visible: !it.modelData.pic && it.modelData.kind !== "text"; mipmap: true
                        source: Quickshell.iconPath(it.modelData.kind === "link" ? "text-html" : it.modelData.url.endsWith("/") ? "folder" : ({ pdf: "application-pdf", zip: "application-zip", mp3: "audio-x-generic", flac: "audio-x-generic", mp4: "video-x-generic", mkv: "video-x-generic", txt: "text-x-generic", md: "text-x-generic" }[it.modelData.name.split(".").pop().toLowerCase()] ?? (it.modelData.name.includes(".") ? "text-x-generic" : "folder")), "text-x-generic")
                    }
                }
                Txt { x: 4; y: 78; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: it.modelData.name; textFormat: Text.PlainText; font.pixelSize: Theme.textSm; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideMiddle }
                MouseArea {
                    id: im
                    anchors.fill: parent
                    hoverEnabled: true
                    property point at
                    onPressed: m => at = Qt.point(m.x, m.y)
                    onPositionChanged: m => { if (pressed && !Shelf.taking && Math.hypot(m.x - at.x, m.y - at.y) > 8) sh.pick([it.modelData], pic); }
                    onDoubleClicked: { if (it.modelData.kind === "file") Menus.open(decodeURIComponent(it.modelData.url.replace("file://", ""))); else if (it.modelData.kind === "link") Quickshell.execDetached(["xdg-open", it.modelData.url]); else Quickshell.execDetached(["wl-copy", it.modelData.text]); }
                }
                Rectangle {
                    x: parent.width - 22; y: 2; width: 20; height: 20; radius: 10; visible: im.containsMouse || xm.containsMouse; color: Theme.dark ? "#48484a" : "#d1d1d6"
                    Sym { anchors.centerIn: parent; text: "close"; size: 13; color: Theme.text }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: Shelf.remove(it.modelData.id) }
                }
            }
        }
    }
    // the drag itself: always a copy, so what is on the shelf stays where it is on disk
    Item {
        id: src
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.onDragFinished: { Drag.active = false; Shelf.taking = false; }
    }
    function pick(list: var, from: Item): void {
        Shelf.taking = true;
        src.Drag.mimeData = Shelf.mime(list);
        from.grabToImage(r => { src.Drag.imageSource = r.url; src.Drag.hotSpot = Qt.point(from.width / 2, from.height / 2); src.Drag.active = true; });
    }
}
