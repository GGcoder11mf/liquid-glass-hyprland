import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

// One notification: app icon (or image) · title · time · body (≤ 3 lines) · close button on hover.
Item {
    id: root
    required property var entry
    property bool showClose: hover.containsMouse
    signal dismissed()
    implicitHeight: Math.max(icon.height, col.implicitHeight) + 2 * 12

    readonly property string iconSrc: {
        const i = entry?.appIcon ?? "";
        if (i.startsWith("/") || i.startsWith("file:")) return i;
        if (i) return Quickshell.iconPath(i, "dialog-information");
        return Apps.icon(entry?.appName ?? "");
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.entry.invoke()
    }

    IconImage {
        id: icon
        x: 12; y: 12
        implicitSize: 34
        source: root.iconSrc
        mipmap: true
    }
    Column {
        id: col
        anchors.left: icon.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        spacing: 1
        Item {
            width: parent.width
            height: title.implicitHeight
            Txt {
                id: title
                width: parent.width - time.implicitWidth - 8
                text: root.entry?.summary || root.entry?.appName || ""
                font.weight: Font.DemiBold
            }
            Txt {
                id: time
                anchors.right: parent.right
                anchors.baseline: title.baseline
                text: Notifs.ago(root.entry?.time ?? new Date())
                color: Theme.text2
                font.pixelSize: Theme.textSm
            }
        }
        Txt {
            width: parent.width
            visible: text !== "" && Prefs.notifPreviews
            text: root.entry?.body ?? ""
            textFormat: Text.StyledText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            color: Theme.text
            opacity: 0.85
            lineHeight: 1.05
        }
        Row {
            visible: (root.entry?.actions ?? []).filter(a => a.identifier !== "default").length > 0
            topPadding: 6
            spacing: 6
            Repeater {
                model: (root.entry?.actions ?? []).filter(a => a.identifier !== "default").slice(0, 3)
                Hover {
                    required property var modelData
                    width: lbl.implicitWidth + 20; height: 24; radius: 12
                    color: hovered ? Theme.fillHover : Theme.fill
                    Txt { id: lbl; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: Theme.textSm; font.weight: Font.Medium }
                    onClicked: { const e = root.entry; modelData.invoke(); if (e) e.banner = false; }
                }
            }
        }
    }
    // close (top-left, like macOS)
    Rectangle {
        visible: root.showClose
        x: 3; y: 3
        width: 20; height: 20; radius: 10
        color: Theme.dark ? Qt.rgba(0.25, 0.25, 0.27, 0.95) : Qt.rgba(0.96, 0.96, 0.97, 0.98)
        border.width: 1
        border.color: Theme.separator
        Sym { anchors.centerIn: parent; text: "close"; size: 13; weight: 600; color: Theme.text2 }
        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dismissed() }
    }
}
