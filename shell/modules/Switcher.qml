import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// ⌘Tab: apps in most-recently-used order on a glass shelf.
// Hold ⌘ and press Tab / ⇧Tab / ← / → to move, Q to quit or H to hide the selected app, ⎋ to cancel;
// let go of ⌘ to switch. The compositor watches ⌘ (keybinds.lua), so the shelf never grabs the keyboard
// and can't get stuck. A quick ⌘Tab tap switches straight to the previous app without showing the shelf.
Scope {
    id: sw
    property bool active: false              // between the first ⌘Tab and ⌘ being let go
    property bool shown: false               // the shelf appears only if ⌘ is held a moment (like macOS)
    property int index: 0
    property var apps: []
    readonly property int icon: 96
    readonly property int cell: icon + 20

    function mruApps() {
        const seen = [];
        const byAddr = a => Windows.all.find(t => t.address === a);
        for (const a of Windows.mru) {
            const t = byAddr(a);
            if (!t || Windows.wsName(t) === "special:minimized") continue;
            const id = Apps.idOf(Windows.cls(t));
            if (id && !seen.includes(id)) seen.push(id);
        }
        for (const id of Windows.apps) if (!seen.includes(id)) seen.push(id);
        return seen;
    }
    function step(dir: int): void {
        if (!active) {
            apps = mruApps();
            if (!apps.length) return;
            index = apps.length > 1 ? (dir > 0 ? 1 : apps.length - 1) : 0;
            active = true;
            Shell.closeAll();
            showDelay.restart();
        } else if (apps.length) {
            index = (index + dir + apps.length) % apps.length;
            shown = true;                     // stepping again means the user is choosing: show now
        }
    }
    function finish(): void { active = false; shown = false; showDelay.stop(); }
    function commit(): void {
        const id = apps[index];
        finish();
        if (id) Windows.activateApp(id, false);
    }
    Timer { id: showDelay; interval: 110; onTriggered: if (sw.active) sw.shown = true }

    Connections {
        target: Shell
        function onSwitcherStep(dir: int): void { sw.step(dir); }
        function onSwitcherAction(what: string): void {
            if (!sw.active) return;
            if (what === "commit") sw.commit();
            else if (what === "cancel") sw.finish();
            else if (what === "hide") { Windows.hideApp(sw.apps[sw.index]); }
            else if (what === "quit") {
                Windows.quitApp(sw.apps[sw.index]);
                sw.apps = sw.apps.filter((_, i) => i !== sw.index);
                sw.index = Math.min(sw.index, sw.apps.length - 1);
                if (!sw.apps.length) sw.finish();
            }
        }
    }

    PanelWindow {
        id: win
        screen: Shell.screen
        visible: sw.shown && sw.apps.length > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-switcher:r28:panel"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: Math.min(sw.apps.length * sw.cell + 28, (screen?.width ?? 1920) - 80)
        implicitHeight: sw.cell + 28
        color: "transparent"

        Glass {
            anchors.fill: parent
            radius: 28
            tint: Theme.glassThick

            ListView {
                id: list
                anchors.fill: parent
                anchors.margins: 14
                orientation: ListView.Horizontal
                interactive: false
                model: sw.apps
                currentIndex: sw.index
                highlightFollowsCurrentItem: true
                highlightMoveDuration: Prefs.reduceMotion ? 0 : 170
                highlightMoveVelocity: -1
                highlight: Rectangle {
                    radius: 20
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.17) : Qt.rgba(0, 0, 0, 0.10)
                    border.width: 1
                    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.05)
                }
                delegate: Item {
                    id: d
                    required property string modelData
                    required property int index
                    width: sw.cell; height: sw.cell
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: sw.icon
                        source: Apps.icon(d.modelData)
                        mipmap: true
                        scale: d.index === sw.index ? 1.07 : 1        // the chosen app leans forward
                        Behavior on scale { enabled: !Prefs.reduceMotion; NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: sw.index = d.index
                        onClicked: { sw.index = d.index; sw.commit(); }
                    }
                }
            }
        }

        // the app's name under the selected icon
        PopupWindow {
            anchor.window: win
            anchor.rect.x: Math.max(0, Math.min(win.width - width, 14 + sw.index * sw.cell + sw.cell / 2 - width / 2 - list.contentX))
            anchor.rect.y: win.height + 8
            visible: win.visible
            implicitWidth: name.implicitWidth + 26
            implicitHeight: 26
            color: "transparent"
            Rectangle {
                anchors.fill: parent
                radius: 13
                color: Theme.dark ? Qt.rgba(0.12, 0.12, 0.13, 0.82) : Qt.rgba(0.98, 0.98, 0.99, 0.9)
                Txt { id: name; anchors.centerIn: parent; text: Apps.name(sw.apps[sw.index] ?? ""); font.weight: Font.Medium }
            }
        }
    }
}
