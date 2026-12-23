import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

// One screen of the lock screen.
Item {
    id: v
    required property var lockRoot
    property string screenName: ""
    readonly property real t: Shell.lockT
    readonly property real ui: Math.max(0, Math.min(1, (t - 0.45) / 0.55))     // controls: last in, first out
    readonly property var ink: Wall.lightTop && false ? "black" : "white"

    WallView {
        id: wall
        anchors.fill: parent
        opacity: v.t
        // same clock as the desktop: it doesn't move. Without a desktop clock it floats up and away.
        clockT: Prefs.desktopClock ? 1 : v.t
        lock: v.t
        transform: Translate { y: 0 }
        layer.enabled: v.t < 1                    // fade the finished picture, not its parts
    }

    MouseArea { anchors.fill: parent; onPressed: { v.power = false; input.forceActiveFocus(); } }

    // ── padlock ──
    Sym {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.048)
        text: v.lockRoot.leaving ? "lock_open" : "lock"
        size: 22; fill: 1; color: "white"
        opacity: v.ui
        scale: v.lockRoot.leaving ? 1.18 : 1
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
    }

    // ── now playing ──
    LensGlass {
        id: media
        visible: Prefs.lockMedia && Media.player !== null && opacity > 0
        opacity: v.ui
        backdrop: wall
        width: 360; height: 128; radius: 28
        x: Math.round((v.width - width) / 2)
        y: Math.round(v.height * 0.60)
        ClippingRectangle {
            x: 16; y: 16; width: 56; height: 56; radius: 12; color: Qt.rgba(1, 1, 1, 0.16)
            Image { anchors.fill: parent; source: Media.art; sourceSize: Qt.size(112, 112); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Sym { anchors.centerIn: parent; visible: Media.art === ""; text: "music_note"; size: 26; fill: 1; color: "white" }
        }
        Column {
            x: 86; y: 24; width: parent.width - 102; spacing: 2
            Txt { width: parent.width; text: Media.title; color: "white"; font.weight: Font.DemiBold; font.pixelSize: 14 }
            Txt { width: parent.width; text: Media.artist; color: Qt.rgba(1, 1, 1, 0.7) }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 80; spacing: 26
            component B: Item {
                id: b
                property string s
                property int z2: 26
                signal hit
                width: 34; height: 34
                Sym { anchors.centerIn: parent; text: b.s; size: b.z2; fill: 1; color: "white"; scale: bm.pressed ? 0.85 : 1 }
                MouseArea { id: bm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() }
            }
            B { s: "fast_rewind"; onHit: Media.prev() }
            B { s: Media.playing ? "pause" : "play_arrow"; z2: 32; onHit: Media.toggle() }
            B { s: "fast_forward"; onHit: Media.next() }
        }
    }

    // ── notifications: never their content ──
    LensGlass {
        id: notes
        readonly property int n: Prefs.lockNotifs === "off" ? 0 : Notifs.count
        visible: n > 0 && opacity > 0
        opacity: v.ui
        backdrop: wall
        width: Math.min(420, nt.implicitWidth + 54); height: 38; radius: 19
        x: Math.round((v.width - width) / 2)
        y: (media.visible ? media.y : Math.round(v.height * 0.70)) - height - 12
        Sym { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "notifications"; size: 18; fill: 1; color: "white" }
        Txt {
            id: nt
            x: 38; anchors.verticalCenter: parent.verticalCenter; color: "white"; font.weight: Font.Medium
            text: notes.n + (notes.n === 1 ? " Notification" : " Notifications") + (Prefs.lockNotifs === "apps" ? " · " + Notifs.groups.slice(0, 3).map(g => g.app).join(", ") : "")
        }
    }

    // ── who + password ──
    ClippingRectangle {
        id: face
        width: 58; height: 58; radius: 29
        anchors.horizontalCenter: parent.horizontalCenter
        y: field.y - 100
        opacity: v.ui
        color: Qt.rgba(1, 1, 1, 0.2)
        Image { anchors.fill: parent; cache: false; source: Sys.avatarUrl; sourceSize: Qt.size(116, 116); fillMode: Image.PreserveAspectCrop }
    }
    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: field.y - 34; opacity: v.ui; text: Sys.userName; color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25) }

    LensGlass {
        id: field
        property real off: 0
        backdrop: wall
        opacity: v.ui
        visible: opacity > 0
        width: 248; height: 40; radius: 20
        x: Math.round((v.width - width) / 2 + off)
        y: Math.round(v.height - 116 + (1 - v.ui) * 24)

        TextInput {
            id: input
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 44
            verticalAlignment: TextInput.AlignVCenter
            focus: true
            enabled: !v.lockRoot.leaving
            echoMode: TextInput.Password
            passwordCharacter: "●"
            color: "white"; font.pixelSize: 11; font.letterSpacing: 4; font.family: Theme.font
            cursorVisible: false
            cursorDelegate: Item {}
            clip: true
            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            onTextEdited: v.lockRoot.message = ""
            onAccepted: v.lockRoot.submit(text)
            Keys.onEscapePressed: { text = ""; v.lockRoot.message = ""; }
            Component.onCompleted: forceActiveFocus()
        }
        Txt { visible: input.text === ""; x: 18; anchors.verticalCenter: parent.verticalCenter; text: "Enter Password"; color: Qt.rgba(1, 1, 1, 0.72) }
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; radius: 15
            visible: input.text !== "" || v.lockRoot.busy
            color: Qt.rgba(1, 1, 1, go.pressed ? 0.45 : 0.26)
            Sym { anchors.centerIn: parent; text: v.lockRoot.busy ? "progress_activity" : "arrow_forward"; size: 18; color: "white"; RotationAnimation on rotation { running: v.lockRoot.busy; from: 0; to: 360; duration: 800; loops: Animation.Infinite; onStopped: target.rotation = 0 } }
            MouseArea { id: go; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: v.lockRoot.submit(input.text) }
        }
        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: field; property: "off"; to: -12; duration: 50 }
            NumberAnimation { target: field; property: "off"; to: 11; duration: 80 }
            NumberAnimation { target: field; property: "off"; to: -8; duration: 80 }
            NumberAnimation { target: field; property: "off"; to: 5; duration: 70 }
            NumberAnimation { target: field; property: "off"; to: 0; duration: 60 }
        }
        Connections { target: v.lockRoot; function onShake(): void { input.text = ""; shakeAnim.restart(); input.forceActiveFocus(); } }
    }
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        y: field.y + field.height + 12
        opacity: v.ui
        text: v.lockRoot.message
        color: "white"; font.weight: Font.Medium
        style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.3)
    }

    // ── corner buttons ──
    component Corner: LensGlass {
        id: c
        property string s
        signal hit
        backdrop: wall; opacity: v.ui; visible: opacity > 0
        width: 46; height: 46; radius: 23; y: v.height - 70
        Sym { anchors.centerIn: parent; text: c.s; size: 21; fill: 1; color: "white" }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.hit() }
    }
    // nobody has logged in yet: nothing to lose, so the computer can be turned off from here
    property bool power: false
    Corner { s: v.lockRoot.fresh ? "power_settings_new" : "bedtime"; x: v.width - 70; onHit: { if (v.lockRoot.fresh) v.power = !v.power; else Quickshell.execDetached(["systemctl", "suspend"]); } }
    LensGlass {
        id: pw
        readonly property var rows: [["bedtime", "Sleep", "suspend"], ["restart_alt", "Restart", "reboot"], ["power_settings_new", "Shut Down", "poweroff"]]
        backdrop: wall; clarity: 0.12; tint: Qt.rgba(0.08, 0.09, 0.13, 0.45)
        opacity: v.power && v.lockRoot.fresh ? v.ui : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        width: 220; height: 16 + rows.length * 34; radius: 18
        x: v.width - width - 24; y: v.height - 70 - height - 12
        Column {
            x: 8; y: 8; width: parent.width - 16
            Repeater {
                model: pw.rows
                Rectangle {
                    id: pr
                    required property var modelData
                    width: parent.width; height: 34; radius: 10; color: pm.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
                    Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; size: 18; fill: 1; color: "white"; text: pr.modelData[0] }
                    Txt { x: 36; anchors.verticalCenter: parent.verticalCenter; text: pr.modelData[1]; color: "white"; font.weight: Font.Medium }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { v.power = false; Quickshell.execDetached(["systemctl", pr.modelData[2]]); } }
                }
            }
        }
    }
    SaverCover { anchors.fill: parent; z: 10; onVisibleChanged: if (!visible) input.forceActiveFocus() }
    Corner { s: Audio.muted ? "volume_off" : "volume_up"; x: 24; onHit: Audio.toggleMute() }
}
