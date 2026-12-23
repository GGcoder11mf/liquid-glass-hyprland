import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A glass panel that flows out of the menu bar (Control Center, Notification Center, status menus) and follows its
// content when that grows. See GlassHost for how glass and content stay together.
// anchorX < 0: right-aligned to the screen; otherwise centred on anchorX (clamped to the screen).
GlassHost {
    id: root
    property real anchorX: -1
    property real maxHeight: (screen?.height ?? 1080) - Theme.barHeight - 2 * Theme.gap - 90
    default property alias content: inner.data
    readonly property real sx: screen?.x ?? 0
    readonly property real sw: screen?.width ?? 1920
    radius: Theme.radiusPanel
    shown: Shell.popup === name
    uid: 10 + ["control", "notifs", "network", "bluetooth", "sound", "media"].indexOf(name)
    keys: WlrKeyboardFocus.OnDemand
    readonly property real wx: Math.round(anchorX < 0 ? sw - implicitWidth - Theme.gap
        : Math.max(Theme.gap, Math.min(sw - implicitWidth - Theme.gap, anchorX - sx - implicitWidth / 2)))
    origin: anchorX < 0 ? 0.92 : Math.max(0, Math.min(1, (anchorX - sx - wx) / implicitWidth))
    want: Qt.rect(wx, Theme.barHeight + 3, implicitWidth, Math.min(maxHeight, inner.childrenRect.y + inner.childrenRect.height))

    Item {
        id: inner
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.ccEdit ? Shell.ccEdit = false : Shell.closePopup()
    }
}
