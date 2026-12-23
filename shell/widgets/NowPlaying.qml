import QtQuick
import Quickshell.Widgets
import qs.services

// Now Playing: artwork, title/artist, progress, transport controls.
Item {
    property color ink: Theme.text            // clear desktop widgets pass their own inks
    property color ink2: Theme.text2
    property color ink3: Theme.text3
    property color inkFill: Theme.fill
    id: root
    property bool compact: false

    ClippingRectangle {
        id: art
        width: root.compact ? 44 : 64
        height: width
        radius: root.compact ? 8 : 12
        color: root.inkFill
        Image {
            anchors.fill: parent
            source: Media.art
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(128, 128)
            asynchronous: true
            visible: status === Image.Ready
        }
        Sym {
            anchors.centerIn: parent
            visible: Media.art === ""
            text: "music_note"
            size: art.width * 0.45
            fill: 1
            color: root.ink2
        }
    }
    Column {
        anchors.left: art.right
        anchors.leftMargin: 12
        anchors.right: root.compact ? controls.left : parent.right
        anchors.rightMargin: root.compact ? 8 : 0
        anchors.verticalCenter: art.verticalCenter
        spacing: 2
        Txt { width: parent.width; text: Media.title; font.weight: Font.DemiBold; color: root.ink }
        Txt { width: parent.width; text: Media.artist; color: root.ink2 }
    }

    // progress
    Item {
        id: prog
        visible: !root.compact
        anchors.top: art.bottom
        anchors.topMargin: 14
        width: parent.width
        height: 18
        Rectangle {
            id: track
            width: parent.width; height: 4; radius: 2
            color: root.inkFill
            Rectangle {
                width: Media.length > 0 ? parent.width * Math.min(1, Media.position / Media.length) : 0
                height: parent.height; radius: 2
                color: root.ink2
            }
        }
        Txt { anchors.left: parent.left; anchors.bottom: parent.bottom; text: Media.fmt(Media.position); font.pixelSize: 10; color: root.ink3; font.features: { "tnum": 1 } }
        Txt { anchors.right: parent.right; anchors.bottom: parent.bottom; text: Media.length > 0 ? "-" + Media.fmt(Media.length - Media.position) : ""; font.pixelSize: 10; color: root.ink3; font.features: { "tnum": 1 } }
    }

    Row {
        id: controls
        anchors.horizontalCenter: root.compact ? undefined : parent.horizontalCenter
        anchors.right: root.compact ? parent.right : undefined
        anchors.verticalCenter: root.compact ? art.verticalCenter : undefined
        anchors.top: root.compact ? undefined : prog.bottom
        anchors.topMargin: 4
        spacing: root.compact ? 2 : 18
        component Ctl: Hover {
            property string icon
            property int sz: 24
            width: sz + 10; height: sz + 10; radius: width / 2
            Sym { anchors.centerIn: parent; text: parent.icon; size: parent.sz; fill: 1; color: root.ink }
        }
        Ctl { visible: !root.compact; icon: "fast_rewind"; onClicked: Media.prev() }
        Ctl { icon: Media.playing ? "pause" : "play_arrow"; sz: root.compact ? 22 : 30; onClicked: Media.toggle() }
        Ctl { icon: "fast_forward"; sz: root.compact ? 20 : 24; onClicked: Media.next() }
    }
}
