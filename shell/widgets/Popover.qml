import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A glass panel that drops from the menu bar (Control Center, Notification Center, status menus).
// The PanelWindow is exactly the glass, so Hyprland's acrylic lens sits on its edge.
// anchorX < 0: right-aligned to the screen; otherwise centred on anchorX (clamped to the screen).
PanelWindow {
    id: root
    property string name
    property real anchorX: -1
    property real radius: Theme.radiusPanel
    property color tint: Theme.glassThick
    property real maxHeight: (screen?.height ?? 1080) - Theme.barHeight - 2 * Theme.gap - 90
    default property alias content: body.data
    readonly property bool shown: Shell.popup === name

    screen: Shell.screen
    visible: shown
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-glass-" + name + ":r" + Math.round(radius) + ":panel"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    readonly property real sx: screen?.x ?? 0
    readonly property real sw: screen?.width ?? 1920
    margins.top: Theme.barHeight + 3
    margins.left: anchorX < 0 ? sw - implicitWidth - Theme.gap
        : Math.max(Theme.gap, Math.min(sw - implicitWidth - Theme.gap, anchorX - sx - implicitWidth / 2))
    implicitHeight: Math.min(maxHeight, body.childrenRect.height)
    color: "transparent"

    // the catcher draws this popover's shadow: keep its rect live (position *and* size)
    Binding {
        target: Shell; property: "popRect"; when: root.shown
        value: Qt.rect(root.margins.left, root.margins.top, root.implicitWidth, root.implicitHeight)
        restoreMode: Binding.RestoreNone
    }

    Glass {
        anchors.fill: parent
        radius: root.radius
        tint: root.tint
        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Shell.closePopup()
        }
    }
}
