import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Desktop widgets. Each one is its own surface, so the compositor's lens refracts the wallpaper at the
// widget's real edge. While dragging, the original stays put (its pointer coordinates stay exact) and a
// ghost on a full-screen surface follows the pointer.
Scope {
    id: root
    // Clear / Tinted, Clarity and Reduce Transparency from System Settings › Appearance, like everything else made of glass
    readonly property string look: Desk.clear ? ":r26:clear" : ":r26:panel"
    readonly property color tint: !Desk.clear ? Theme.glassThick : Qt.rgba(1, 1, 1, 0.025)

    Variants {
        model: Prefs.widgets ? Prefs.widgetOrder.filter(id => Prefs.widgetData[id]) : []
        PanelWindow {
            id: win
            required property string modelData
            readonly property var d: Prefs.widgetData[modelData] ?? { type: "clock", size: "s", x: 24, y: 54 }
            readonly property bool dragging: Desk.dragId === modelData
            screen: Quickshell.screens[0]
            visible: !Shell.away && Windows.ground && !Windows.fullscreen && (!Stage.busy || Shell.widgetEdit)      // see Windows.ground
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "macos-glass-widget" + root.look
            // Hyprland only keeps a drag on its surface while something has keyboard focus: on an empty desktop, take it
            WlrLayershell.keyboardFocus: !Windows.active || ["notes", "reminders"].includes(d.type) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; left: true }
            margins.left: Math.max(0, Math.min(d.x, (screen?.width ?? 1920) - implicitWidth))
            margins.top: Math.max(0, Math.min(d.y, (screen?.height ?? 1080) - implicitHeight))
            implicitWidth: Desk.sizes[d.size][0]
            implicitHeight: Desk.sizes[d.size][1]
            color: "transparent"

            Item {
                anchors.fill: parent
                opacity: win.dragging ? 0 : 1
                Glass { anchors.fill: parent; radius: 26; tint: root.tint; rim: 0; bevel: 0; sheen: 0.3 }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real px: 0
                property real py: 0
                onPressed: m => {
                    px = m.x; py = m.y;
                    if (m.button === Qt.RightButton) Shell.openMenu("widget", Desk.menu(win.modelData), win.margins.left + m.x, win.margins.top + m.y, false);
                    else Shell.closePopup();
                }
                onPositionChanged: m => {
                    if (!(m.buttons & Qt.LeftButton)) return;
                    if (!win.dragging && Math.hypot(m.x - px, m.y - py) < 6) return;
                    Desk.dragX = win.margins.left + m.x - px;
                    Desk.dragY = win.margins.top + m.y - py;
                    Desk.dragId = win.modelData;
                }
                onReleased: {
                    if (!win.dragging) return;
                    const p = Desk.place(win.d.size, Desk.dragX, Desk.dragY, win.modelData);
                    Desk.update(win.modelData, { x: p.x, y: p.y });
                    Desk.dragId = "";
                }
                onCanceled: Desk.dragId = ""
            }
            WidgetBody {
                anchors.fill: parent
                opacity: win.dragging ? 0 : 1
                enabled: !Shell.widgetEdit
                uid: win.modelData; type: win.d.type; size: win.d.size; cfg: win.d.cfg ?? ({})
                onStore: (k, v) => Desk.cfg(win.modelData, k, v)
            }
            // remove button while editing
            Rectangle {
                visible: Shell.widgetEdit && !win.dragging
                x: 6; y: 6; width: 24; height: 24; radius: 12
                color: Theme.dark ? "#e8e8ed" : "#ffffff"
                Rectangle { anchors.centerIn: parent; width: 11; height: 2.4; radius: 1; color: "#1d1d1f" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Desk.remove(win.modelData) }
            }
        }
    }

    // ── ghost that follows the pointer ──
    PanelWindow {
        id: ghost
        readonly property var d: Prefs.widgetData[Desk.dragId] ?? null
        visible: d !== null
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-widgetdrag:in" + root.look
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: gi }
        // where it will land
        Rectangle {
            readonly property var p: ghost.d ? Desk.place(ghost.d.size, Desk.dragX, Desk.dragY, Desk.dragId) : Qt.point(0, 0)
            x: p.x; y: p.y; width: gi.width; height: gi.height; radius: 26
            color: Qt.rgba(1, 1, 1, 0.10); border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.35)
        }
        Item {
            id: gi
            x: Math.round(Desk.dragX); y: Math.round(Desk.dragY)
            width: Desk.sizes[ghost.d?.size ?? "s"][0]; height: Desk.sizes[ghost.d?.size ?? "s"][1]
            Glass { anchors.fill: parent; radius: 26; tint: root.tint; rim: 0; bevel: 0; sheen: 0.3 }
            Loader {
                anchors.fill: parent
                active: ghost.d !== null
                sourceComponent: WidgetBody { type: ghost.d?.type ?? "clock"; size: ghost.d?.size ?? "s"; cfg: ghost.d?.cfg ?? ({}); enabled: false }
            }
        }
    }

    // ── gallery ──
    PanelWindow {
        id: gal
        property string tab: "Widgets"
        visible: Shell.widgetEdit
        onVisibleChanged: if (visible) AppWidgets.load()
        screen: Shell.screen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-gallery:r28:panel"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        anchors.bottom: true
        margins.bottom: 12
        implicitWidth: Math.min(1180, (screen?.width ?? 1920) - 40)
        implicitHeight: 292
        color: "transparent"
        Glass {
            anchors.fill: parent; radius: 28; tint: Theme.glassThick
            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Shell.widgetEdit = false
                Keys.onRightPressed: scroll(400)
                Keys.onLeftPressed: scroll(-400)
                property real to: -14
                function scroll(d) { if (!wheelRun.running) to = lv.contentX; to = Math.max(-14, Math.min(lv.contentWidth - lv.width + 14, to + d)); wheelRun.restart(); lv.contentX = to; }
                Timer { id: wheelRun; interval: 280 }
                MouseArea { z: 5; anchors.fill: lv; acceptedButtons: Qt.NoButton; onWheel: w => parent.scroll(-(w.angleDelta.y || w.angleDelta.x) * 1.6) }
                Txt { x: 22; y: 16; visible: false; text: "" }
                Row {
                    x: 18; y: 12; spacing: 4
                    Repeater {
                        model: AppWidgets.defs.length ? ["Widgets", "Apps", "Clocks"] : ["Widgets", "Clocks"]
                        Hover {
                            required property string modelData
                            readonly property bool on: gal.tab === modelData
                            width: tl.implicitWidth + 24; height: 28; radius: 14; color: on ? Theme.fillHover : hovered ? Theme.fill : "transparent"
                            Txt { id: tl; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 15; font.weight: parent.on ? Font.Bold : Font.Medium; color: parent.on ? Theme.text : Theme.text2 }
                            onClicked: gal.tab = modelData
                        }
                    }
                }
                Txt { x: 270; y: 18; text: "Click a size to add it. Drag widgets on the desktop to move them."; color: Theme.text2 }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 16; y: 12
                    width: dl.implicitWidth + 28; height: 28; radius: 14; color: Theme.accent
                    Txt { id: dl; anchors.centerIn: parent; text: "Done"; color: Theme.accentInk; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Shell.widgetEdit = false }
                }
                ListView {
                    id: lv
                    x: 8; y: 52; width: parent.width - 16; height: 228
                    orientation: ListView.Horizontal; spacing: 14; clip: true
                    leftMargin: 14; rightMargin: 14
                    model: gal.tab === "Clocks" ? Desk.clockCards : gal.tab === "Apps" ? Desk.appCards : Desk.types
                    onModelChanged: { contentX = -14; parent.to = -14; }
                    cacheBuffer: 12000            // exact contentWidth: cards have different widths
                    Behavior on contentX { enabled: !lv.moving; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    delegate: Item {
                        id: card
                        required property var modelData
                        readonly property string big: modelData.sizes[0]
                        // tall and very wide ones are shown smaller
                        readonly property real k: Math.min(1, 160 / Desk.sizes[big][1], 340 / Desk.sizes[big][0])
                        width: Math.max(chips.implicitWidth + 4, Desk.sizes[big][0] * k); height: 224
                        Rectangle {
                            width: Desk.sizes[card.big][0] * card.k; height: Desk.sizes[card.big][1] * card.k; y: (160 - height) / 2; radius: 26 * card.k
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: Desk.clear && !Theme.dark ? Qt.rgba(0.24, 0.40, 0.66, 0.75) : Theme.tile      // white previews need something behind them
                            scale: cm.pressed ? 0.96 : cm.containsMouse ? 1.02 : 1
                            Behavior on scale { NumberAnimation { duration: 140 } }
                            WidgetBody { width: Desk.sizes[card.big][0]; height: Desk.sizes[card.big][1]; scale: card.k; transformOrigin: Item.TopLeft; type: card.modelData.type; size: card.big; cfg: card.modelData.cfg ?? ({}); live: false; enabled: false }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Desk.add(card.modelData.type, card.big, card.modelData.cfg) }
                        }
                        Txt { x: 4; y: 168; text: card.modelData.name; font.weight: Font.DemiBold }
                        Row {
                            id: chips
                            x: 2; y: 190; spacing: 6
                            Repeater {
                                model: card.modelData.sizes
                                Hover {
                                    required property string modelData
                                    width: sl.implicitWidth + 16; height: 22; radius: 11; color: hovered ? Theme.fillHover : Theme.fill
                                    Txt { id: sl; anchors.centerIn: parent; font.pixelSize: 11; text: Desk.sizeNames[parent.modelData] }
                                    onClicked: Desk.add(card.modelData.type, modelData, card.modelData.cfg)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
