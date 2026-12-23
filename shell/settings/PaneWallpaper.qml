import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    Component.onCompleted: Wall.rescan()
    Component.onDestruction: Wall.fakeHour = -1

    component Thumb: Column {
        id: th
        property string path: ""
        property string name: ""
        property string badge: ""
        property bool on: false
        default property alias face: box.data
        signal picked
        signal alt
        spacing: 4
        Rectangle {
            id: box
            width: 122; height: 76; radius: 8
            color: "#1c1c1e"
            Image {
                anchors.fill: parent
                visible: th.path !== ""
                source: th.path ? "file://" + th.path : ""
                sourceSize: Qt.size(244, 152)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Sym { anchors.centerIn: parent; visible: th.badge !== ""; text: th.badge; size: 30; fill: 1; color: "white" }
            Rectangle { z: 5; anchors.fill: parent; anchors.margins: th.on ? -3 : 0; radius: 9; color: "transparent"; border.width: th.on ? 3 : 1; border.color: th.on ? Theme.accent : Qt.rgba(1, 1, 1, 0.12) }
            MouseArea { z: 6; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: m => m.button === Qt.RightButton ? th.alt() : th.picked() }
        }
        Txt { width: 122; text: th.name; font.pixelSize: Theme.textSm; color: Theme.text2; horizontalAlignment: Text.AlignHCenter }
    }

    Group {
        title: "Dynamic"
        footer: Wall.sets.length ? "" : "Put .heic dynamic desktops, videos, or folders of pictures named by hour (06.jpg, 18-30.jpg) in ~/Pictures/Wallpapers to see them here."
        Flow {
            width: parent.width; padding: 14; spacing: 12
            Thumb { name: "Glass Hills"; on: Wall.kind === "hills"; onPicked: { Prefs.wallpaperDark = ""; Prefs.wallpaper = ""; } Hills { anchors.fill: parent } }
            Repeater {
                model: Wall.sets
                Thumb {
                    required property string modelData
                    readonly property bool video: /\.(mp4|webm|mkv|mov)$/i.test(modelData)
                    badge: video ? "play_circle" : "schedule"
                    name: modelData.split("/").pop()
                    on: Prefs.wallpaper === modelData
                    onPicked: { Prefs.wallpaperDark = ""; Prefs.wallpaper = modelData; }
                }
            }
        }
        SChoice {
            label: "Glass Hills colours"
            visible: Wall.kind === "hills"
            key: "hillsMode"
            options: [{ value: "time", label: "Follow the time of day" }, { value: "appearance", label: "Follow light / dark" }]
        }
        SSlider {
            label: "Preview the day"
            sub: "Only while this page is open"
            visible: Wall.kind === "hills" || Wall.kind === "set"
            from: 0; to: 24; step: 0.25
            value: Wall.hour
            fmt: v => String(Math.floor(v) % 24).padStart(2, "0") + ":" + String(Math.round((v % 1) * 60)).padStart(2, "0")
            onMoved: v => Wall.fakeHour = v
        }
    }
    Group {
        title: "Pictures"
        footer: Wall.list.length ? "From ~/Pictures and ~/Pictures/Wallpapers. Right-click a picture to use it in dark mode only." : "Put images in ~/Pictures/Wallpapers to see them here."
        Flow {
            width: parent.width; padding: 14; spacing: 12
            Repeater {
                model: Wall.list
                Thumb {
                    required property string modelData
                    path: modelData
                    name: Prefs.wallpaperDark === modelData ? "Dark mode" : modelData.split("/").pop()
                    on: Prefs.wallpaper === modelData || Prefs.wallpaperDark === modelData
                    onPicked: { if (Prefs.wallpaperDark === modelData) Prefs.wallpaperDark = ""; Prefs.wallpaper = modelData; }
                    onAlt: Prefs.wallpaperDark = Prefs.wallpaperDark === modelData ? "" : modelData
                }
            }
        }
        SChoice { label: "Change picture"; key: "wallRotate"; options: [{ value: 0, label: "Never" }, { value: 5, label: "Every 5 minutes" }, { value: 15, label: "Every 15 minutes" }, { value: 60, label: "Every hour" }, { value: 1440, label: "Every day" }] }
        SToggle { label: "Tint pictures with the time of day"; sub: "Warm at sunrise and sunset, dim and blue at night"; key: "wallTimeTint" }
        SChoice {
            label: "Fit"
            key: "wallFit"
            options: [{ value: "fill", label: "Fill Screen" }, { value: "fit", label: "Fit to Screen" }, { value: "center", label: "Centre" }, { value: "stretch", label: "Stretch to Fill" }]
        }
    }
    Group {
        title: "Clock"
        footer: "The same clock is on the desktop and the lock screen."
        SToggle { label: "Show on the desktop"; key: "desktopClock" }
        SToggle { label: "Depth effect"; sub: Wall.kind === "video" ? "Not available for video" : Wall.cutting ? "Measuring depth in this picture… (about 5 seconds, once)" : Wall.depthFailed ? "This picture couldn’t be read" : "What is near in the picture stands in front of the clock. Worked out on this computer."; key: "depthEffect" }
        SChoice {
            label: "In front of the clock"
            visible: Prefs.depthEffect && Wall.depth !== null
            segmented: true
            value: Wall.depthMode
            onPicked: v => Wall.setDepth({ mode: v })
            options: Wall.depth?.subject ? [{ value: "near", label: "Whatever is near" }, { value: "subject", label: "Subject" }, { value: "both", label: "Both" }] : [{ value: "near", label: "Whatever is near" }]
        }
        SSlider {
            label: "How much is in front"
            visible: Prefs.depthEffect && Wall.depth !== null && Wall.depthMode !== "subject"
            from: 0.02; to: 0.98; step: 0.01
            value: 1 - Wall.depthCut
            fmt: v => Math.round(v * 100) + "%"
            onMoved: v => Wall.setDepth({ cut: Math.round((1 - v) * 100) / 100 })
        }
        SRow { visible: Wall.depth !== null && Prefs.wallDepth[Wall.image] !== undefined; label: "Depth of this picture"; SButton { text: "Automatic"; onClicked: Wall.setDepth(null) } }
        SRow { label: "Face, colour, size and position"; sub: Clocks.current.name; SButton { text: "Edit Clock…"; primary: true; onClicked: Shell.openSettings("clock") } }
    }
}
