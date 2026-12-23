import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Notification banners: top-right, one glass surface each, stacked, slide in from the right.
Variants {
    model: Notifs.banners

    PanelWindow {
        id: b
        required property var modelData
        readonly property int index: Notifs.banners.indexOf(modelData)
        screen: Shell.screen
        visible: index >= 0 && index < 4 && Shell.popup !== "notifs"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-banner:r" + Theme.radiusPanel + ":panel"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; right: true }
        margins.right: Theme.gap
        margins.top: Theme.barHeight + Theme.gap + offset
        readonly property real offset: {
            let y = 0;
            for (let i = 0; i < index; i++) y += (Notifs.banners[i]?.height ?? 72) + Theme.gap;
            return y;
        }
        implicitWidth: 360
        implicitHeight: card.implicitHeight
        onImplicitHeightChanged: modelData.height = implicitHeight
        color: "transparent"

        Timer {
            interval: b.modelData.timeout
            running: b.modelData.timeout > 0 && !card.showClose
            onTriggered: b.modelData.banner = false
        }
        Glass {
            anchors.fill: parent
            radius: Theme.radiusPanel
            tint: Theme.glassThick
            NotifCard {
                id: card
                anchors.fill: parent
                entry: b.modelData
                onDismissed: b.modelData.banner = false
            }
        }
    }
}
