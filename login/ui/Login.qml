import QtQuick
import QtQuick.Effects
import "services"
import "widgets"

// The login screen. Same picture, clock and glass as the lock screen (shell/widgets/LockView.qml).
Item {
    id: v
    readonly property string dir: "file://" + Prefs.s("data", "/var/lib/liquid-glass-login")
    readonly property bool primary: typeof primaryScreen === "undefined" || primaryScreen
    property real ui: 0                          // controls fade in once the picture is there
    property bool busy: false
    property string message: ""
    property int userAt: Math.max(0, userModel.lastIndex)
    property int sessionAt: Math.max(0, sessionModel.lastIndex)
    property var user: ({ name: userModel.lastUser, real: "", icon: "" })
    property var sessions: []
    property var users: []
    property string menu: ""                     // "" sessions users power
    focus: true
    Component.onCompleted: { show.start(); input.forceActiveFocus(); }
    NumberAnimation { id: show; target: v; property: "ui"; to: 1; duration: Prefs.reduceMotion ? 1 : 420; easing.type: Easing.OutCubic }

    Instantiator { model: userModel; delegate: QtObject { required property string name; required property string realName; required property string icon; required property int index; Component.onCompleted: { v.users = v.users.concat([{ name: name, real: realName, icon: icon, i: index }]); if (index === v.userAt) v.user = { name: name, real: realName, icon: icon }; } } }
    Instantiator { model: sessionModel; delegate: QtObject { required property string name; required property int index; Component.onCompleted: v.sessions = v.sessions.concat([{ name: name, i: index }]) } }

    Item {
        id: wall
        anchors.fill: parent
        Item {
            id: back
            anchors.fill: parent
            Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#1f3470" } GradientStop { position: 0.6; color: "#7a5a9e" } GradientStop { position: 1; color: "#f6aa7e" } } }
            Image { id: pic; anchors.fill: parent; source: v.dir + "/back.png"; fillMode: Image.PreserveAspectCrop; cache: false }
        }
        DepthClock { anchors.fill: parent; back: back; front: Wall.layered ? front : null; lock: 1 }
        Image { id: front; anchors.fill: parent; source: Wall.layered ? v.dir + "/front.png" : ""; fillMode: Image.PreserveAspectCrop; cache: false; opacity: Prefs.b("faint", false) ? 0.35 : 1 }
        Rectangle { anchors.fill: parent; color: Wall.timeTint; visible: color.a > 0 }
    }
    MouseArea { anchors.fill: parent; onPressed: { v.menu = ""; input.forceActiveFocus(); } }

    function submit() {
        if (busy || input.text === "") return;
        busy = true; message = "";
        sddm.login(user.name, input.text, sessionAt);
    }
    Connections {
        target: sddm
        function onLoginFailed() { v.busy = false; v.message = "Wrong password"; input.text = ""; shake.restart(); input.forceActiveFocus(); }
        function onLoginSucceeded() { v.message = ""; show.stop(); out.start(); }
        function onInformationMessage(m) { v.message = m; }
    }
    Timer { running: v.busy; interval: 20000; onTriggered: { v.busy = false; v.message = "No answer. Try again."; } }       // never stuck
    NumberAnimation { id: out; target: v; property: "ui"; to: 0; duration: 260; easing.type: Easing.InCubic }

    // ── who + password ──
    Item {
        id: face
        visible: v.primary
        width: 58; height: 58
        anchors.horizontalCenter: parent.horizontalCenter
        y: field.y - 100
        opacity: v.ui
        Rectangle { id: fm; anchors.fill: parent; radius: 29; color: "white"; visible: false; layer.enabled: true }
        Rectangle { anchors.fill: parent; radius: 29; color: Qt.rgba(1, 1, 1, 0.2) }
        Sym { anchors.centerIn: parent; visible: fi.status !== Image.Ready; text: "person"; size: 34; fill: 1; color: "white" }
        Image {
            id: fi
            anchors.fill: parent; sourceSize: Qt.size(116, 116); fillMode: Image.PreserveAspectCrop; cache: false; visible: false
            source: v.user.name === Prefs.s("user", "") ? v.dir + "/avatar" : v.user.icon
        }
        MultiEffect { anchors.fill: parent; visible: fi.status === Image.Ready; source: fi; maskEnabled: true; maskSource: fm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        MouseArea { anchors.fill: parent; enabled: v.users.length > 1; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: v.menu = v.menu === "users" ? "" : "users" }
    }
    Txt { visible: v.primary; anchors.horizontalCenter: parent.horizontalCenter; y: field.y - 34; opacity: v.ui; text: v.user.real || v.user.name; color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25) }

    LensGlass {
        id: field
        property real off: 0
        backdrop: wall
        opacity: v.ui
        visible: v.primary && opacity > 0
        width: 248; height: 40; radius: 20
        x: Math.round((v.width - width) / 2 + off)
        y: Math.round(v.height - 116 + (1 - v.ui) * 24)
        TextInput {
            id: input
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 44
            verticalAlignment: TextInput.AlignVCenter
            focus: true; enabled: !v.busy
            echoMode: TextInput.Password; passwordCharacter: "●"
            color: "white"; font.pixelSize: 11; font.letterSpacing: 4; font.family: Theme.font
            cursorDelegate: Item {}
            clip: true
            onTextEdited: v.message = ""
            onAccepted: v.submit()
            Keys.onEscapePressed: { text = ""; v.message = ""; v.menu = ""; }
        }
        Txt { visible: input.text === ""; x: 18; anchors.verticalCenter: parent.verticalCenter; text: "Enter Password"; color: Qt.rgba(1, 1, 1, 0.72) }
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; radius: 15
            visible: input.text !== "" || v.busy
            color: Qt.rgba(1, 1, 1, go.pressed ? 0.45 : 0.26)
            Sym { anchors.centerIn: parent; text: v.busy ? "progress_activity" : "arrow_forward"; size: 18; color: "white"; RotationAnimation on rotation { running: v.busy; from: 0; to: 360; duration: 800; loops: Animation.Infinite } }
            MouseArea { id: go; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: v.submit() }
        }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: field; property: "off"; to: -12; duration: 50 }
            NumberAnimation { target: field; property: "off"; to: 11; duration: 80 }
            NumberAnimation { target: field; property: "off"; to: -8; duration: 80 }
            NumberAnimation { target: field; property: "off"; to: 5; duration: 70 }
            NumberAnimation { target: field; property: "off"; to: 0; duration: 60 }
        }
    }
    Txt {
        visible: v.primary
        anchors.horizontalCenter: parent.horizontalCenter; y: field.y + field.height + 12; opacity: v.ui
        text: v.message || (keyboard.capsLock ? "Caps Lock is on" : "")
        color: "white"; font.weight: Font.Medium; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.3)
    }

    // ── corner buttons ──
    component Corner: LensGlass {
        id: c
        property string s
        signal hit
        backdrop: wall; opacity: v.ui; visible: v.primary && opacity > 0
        width: 46; height: 46; radius: 23; y: v.height - 70
        Sym { anchors.centerIn: parent; text: c.s; size: 21; fill: 1; color: "white"; scale: cm.pressed ? 0.88 : 1 }
        MouseArea { id: cm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.hit() }
    }
    Corner { s: "power_settings_new"; x: v.width - 70; onHit: v.menu = v.menu === "power" ? "" : "power" }
    Corner { visible: v.primary && v.sessions.length > 1 && opacity > 0; s: "desktop_windows"; x: 24; onHit: v.menu = v.menu === "sessions" ? "" : "sessions" }

    LensGlass {
        id: list
        readonly property var rows: v.menu === "sessions" ? v.sessions.map(s => ({ t: s.name, on: s.i === v.sessionAt, go: () => v.sessionAt = s.i }))
            : v.menu === "users" ? v.users.map(u => ({ t: u.real || u.name, on: u.name === v.user.name, go: () => { v.userAt = u.i; v.user = u; input.text = ""; } }))
            : [{ t: "Sleep", i: "bedtime", ok: sddm.canSuspend, go: () => sddm.suspend() }, { t: "Restart", i: "restart_alt", ok: sddm.canReboot, go: () => sddm.reboot() }, { t: "Shut Down", i: "power_settings_new", ok: sddm.canPowerOff, go: () => sddm.powerOff() }].filter(r => r.ok)
        backdrop: wall; clarity: 0.12; tint: Qt.rgba(0.08, 0.09, 0.13, 0.45)
        opacity: v.menu !== "" ? 1 : 0
        visible: v.primary && opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        width: 220; height: 16 + rows.length * 34; radius: 18
        x: v.menu === "power" ? v.width - width - 24 : v.menu === "users" ? Math.round((v.width - width) / 2) : 24
        y: (v.menu === "users" ? face.y : v.height - 70) - height - 12
        Column {
            x: 8; y: 8; width: parent.width - 16
            Repeater {
                model: list.rows
                Rectangle {
                    id: r
                    required property var modelData
                    width: parent.width; height: 34; radius: 10; color: rm.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
                    Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; size: 18; fill: 1; color: "white"; text: r.modelData.i ?? (r.modelData.on ? "check" : "") }
                    Txt { x: 36; width: parent.width - 44; height: parent.height; text: r.modelData.t; color: "white"; font.weight: Font.Medium }
                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { const g = r.modelData.go; v.menu = ""; g(); input.forceActiveFocus(); } }
                }
            }
        }
    }
}
