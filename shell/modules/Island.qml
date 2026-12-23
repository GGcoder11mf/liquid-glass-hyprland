import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Dynamic Island: a black pill in the middle of the menu bar. It appears when something is going on
// (music, a timer, a device connecting, volume …), grows into a player on hover, and flows back into
// the top edge of the screen when it is over (never fades: see shaders/island.frag).
PanelWindow {
    id: win
    screen: Shell.screen
    visible: Prefs.island && !Windows.fullscreen && Shell.lockT < 0.9 && (out || t > 0.001)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-island"
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    implicitWidth: 480
    implicitHeight: 220
    color: "transparent"
    mask: Region { item: pill }

    property var ev: null                      // current event { icon, title, sub, tint } or { volume: true }
    property bool hover: false
    readonly property bool hasMedia: Prefs.islandMedia && Media.player !== null && (Media.playing || lingering)
    property bool lingering: false
    readonly property bool hasTimer: Shell.timerEnd > 0
    readonly property string mode: ev ? (ev.volume ? "volume" : "event") : hover && hasMedia ? "player" : hover && hasTimer ? "timerBig" : hasMedia ? "media" : hasTimer ? "timer" : ""

    // 0 = absorbed by the screen edge … 1 = hanging free
    readonly property bool out: mode !== "" && Shell.lockT < 0.05
    property string face: ""                   // what it shows; kept while it is being pulled in
    onModeChanged: if (mode !== "") face = mode
    property real t: 0
    onOutChanged: { tA.stop(); tA.to = out ? 1 : 0; tA.duration = Prefs.reduceMotion ? 0 : out ? 460 : 540; tA.easing.type = out ? Easing.OutBack : Easing.InOutCubic; tA.start(); }
    NumberAnimation { id: tA; target: win; property: "t"; easing.overshoot: 1.2 }
    function ss(a: real, b: real, x: real): real { const u = Math.max(0, Math.min(1, (x - a) / (b - a))); return u * u * (3 - 2 * u); }

    Timer { id: evOff; interval: 2400; onTriggered: win.ev = null }
    function show(e: var, ms: int): void { if (!Prefs.islandEvents) return; ev = e; evOff.interval = ms; evOff.restart(); }
    Connections {
        target: Shell
        function onIslandEvent(icon: string, title: string, sub: string, tint: color): void { win.show({ icon: icon, title: title, sub: sub, tint: tint.a > 0 ? tint : "white" }, 2600); }
        function onHud(kind: string): void {
            if (kind === "volume") win.show({ volume: true }, 1400);
            else win.show({ icon: Audio.micMuted ? "mic_off" : "mic", title: "Microphone", sub: Audio.micMuted ? "Muted" : "On", tint: Audio.micMuted ? Theme.red : "white" }, 1600);
        }
    }
    Connections { target: Prefs; enabled: Prefs.loaded; function onDndChanged(): void { win.show({ icon: "do_not_disturb_on", title: "Focus", sub: Prefs.dnd ? "On" : "Off", tint: "#a78bfa" }, 1800); } }
    Connections {
        target: Media
        function onPlayingChanged(): void { win.lingering = !Media.playing; if (win.lingering) linger.restart(); }
    }
    Timer { id: linger; interval: 8000; onTriggered: win.lingering = false }
    // Bluetooth connect / disconnect
    property var btBefore: null
    readonly property string btNow: Bt.connected.map(d => d.name).join("\n")
    onBtNowChanged: {
        const now = btNow ? btNow.split("\n") : [];
        if (btBefore !== null) {
            const add = now.find(n => !btBefore.includes(n)), gone = btBefore.find(n => !now.includes(n));
            const d = Bt.connected.find(x => x.name === add);
            if (add) show({ icon: Bt.icon(d), title: add, sub: d?.batteryAvailable ? Math.round(d.battery * 100) + "%" : "Connected", tint: Theme.green }, 3000);
            else if (gone) show({ icon: "bluetooth_disabled", title: gone, sub: "Disconnected", tint: "white" }, 2200);
        }
        btBefore = now;
    }
    Timer { interval: 3000; running: true; onTriggered: if (win.btBefore === null) win.btBefore = win.btNow ? win.btNow.split("\n") : [] }

    property real left: 0
    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: win.hasTimer && win.visible; onTriggered: win.left = Math.max(0, Shell.timerEnd - Date.now()) }
    readonly property string leftText: { const s = Math.ceil(left / 1000); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }

    ShaderEffect {
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property vector4d box: Qt.vector4d(pill.x + pill.width / 2, pill.y + pill.height / 2, pill.width / 2, pill.height / 2)
        property real radius: Math.min(pill.height / 2, 38)
        property real goo: 40 * win.ss(0, 0.3, win.t) * (1 - win.ss(0.62, 0.98, win.t))
        fragmentShader: Qt.resolvedUrl("../shaders/island.frag.qsb")
    }
    Item {
        id: pill
        readonly property var dim: ({ "": [90, 24], media: [win.hasTimer ? 270 : 200, 26], timer: [128, 26], event: [Math.max(230, Math.min(400, evT.implicitWidth + evS.implicitWidth + 84)), 40],
            volume: [260, 36], player: [390, 176], timerBig: [280, 78] })[win.out ? win.mode : ""] ?? [90, 24]
        anchors.horizontalCenter: parent.horizontalCenter
        y: -(height + 3) + (height + 5) * win.t
        width: dim[0]; height: dim[1]
        clip: true
        Behavior on width { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on height { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 340; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }

        HoverHandler { onHoveredChanged: { if (hovered) inT.restart(); else { inT.stop(); outT.restart(); } } }
        Timer { id: inT; interval: 160; onTriggered: { outT.stop(); win.hover = true; } }
        Timer { id: outT; interval: 260; onTriggered: win.hover = false }

        component Face: Item {
            property bool on: false
            anchors.fill: parent
            opacity: on ? 1 : 0
            visible: opacity > 0 && win.t > 0.3
            Behavior on opacity { NumberAnimation { duration: on ? 220 : 90 } }
        }
        component Art: ClippingRectangle {
            property real sz: 20
            width: sz; height: sz; radius: sz * 0.24; color: "#2c2c2e"
            Image { anchors.fill: parent; source: Media.art; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Sym { anchors.centerIn: parent; visible: Media.art === ""; text: "music_note"; size: parent.sz * 0.6; fill: 1; color: "white" }
        }
        component Wave: Row {
            property real h: 14
            height: h; spacing: 2
            Repeater {
                model: 5
                Rectangle {
                    id: bar
                    required property int index
                    property real v: 0.25
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2.5; radius: 1.25; height: Math.max(2.5, parent.h * v); color: "#ff5a7a"
                    Behavior on v { NumberAnimation { duration: 170 } }
                    Timer { interval: 190 + bar.index * 13; repeat: true; running: Media.playing && win.visible && !Prefs.reduceMotion; onTriggered: bar.v = 0.25 + Math.random() * 0.75; onRunningChanged: if (!running) bar.v = 0.2 }
                }
            }
        }

        // compact: music (+ timer)
        Face {
            on: win.face === "media" && win.t > (win.out ? 0.6 : 0.88)
            Art { x: 5; anchors.verticalCenter: parent.verticalCenter; sz: 18 }
            Txt { x: 30; anchors.verticalCenter: parent.verticalCenter; width: 128; text: Media.title; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
            Txt { visible: win.hasTimer; anchors.right: wv.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: win.leftText; color: Theme.orange; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            Wave { id: wv; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter }
        }
        // compact: timer
        Face {
            on: win.face === "timer" && win.t > (win.out ? 0.6 : 0.88)
            Sym { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "timer"; size: 16; fill: 1; color: Theme.orange }
            Txt { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: win.leftText; color: Theme.orange; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
        }
        Face {
            on: win.face === "timerBig" && win.t > (win.out ? 0.6 : 0.88)
            Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: 22; color: Qt.rgba(1, 0.62, 0.04, 0.25); Sym { anchors.centerIn: parent; text: "close"; size: 22; color: Theme.orange } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Shell.stopTimer() } }
            Txt { x: 72; anchors.verticalCenter: parent.verticalCenter; width: 90; text: Shell.timerName || "Timer"; color: Theme.orange; font.weight: Font.Medium }
            Txt { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: win.leftText; color: Theme.orange; font.family: Theme.display; font.pixelSize: 32; font.features: { "tnum": 1 } }
        }
        // event
        Face {
            on: win.face === "event" && win.t > (win.out ? 0.6 : 0.88)
            Sym { x: 13; anchors.verticalCenter: parent.verticalCenter; text: win.ev?.icon ?? ""; size: 22; fill: 1; color: win.ev?.tint ?? "white" }
            Txt { id: evT; x: 44; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 230); text: win.ev?.title ?? ""; color: "white"; font.weight: Font.DemiBold }
            Txt { id: evS; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: win.ev?.sub ?? ""; color: win.ev?.tint ?? "white"; font.weight: Font.Medium }
        }
        // volume
        Face {
            on: win.face === "volume" && win.t > (win.out ? 0.6 : 0.88)
            Sym { x: 12; anchors.verticalCenter: parent.verticalCenter; text: Audio.icon; size: 20; fill: 1; color: "white" }
            Rectangle {
                x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; height: 6; radius: 3; color: "#3a3a3c"
                Rectangle { height: 6; radius: 3; color: "white"; width: parent.width * (Audio.muted ? 0 : Math.min(1, Audio.volume)); Behavior on width { NumberAnimation { duration: 90 } } }
            }
        }
        // player
        Face {
            on: win.face === "player" && win.t > (win.out ? 0.6 : 0.88)
            Art { x: 20; y: 18; sz: 62 }
            Column {
                x: 96; y: 28; width: 226; spacing: 2
                Txt { width: parent.width; text: Media.title; color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: Media.artist; color: "#a1a1a6" }
            }
            Wave { anchors.right: parent.right; anchors.rightMargin: 24; y: 38; h: 22 }
            Rectangle {
                x: 64; y: 98; width: parent.width - 128; height: 6; radius: 3; color: "#3a3a3c"
                Rectangle { height: 6; radius: 3; color: "white"; width: Media.length > 0 ? parent.width * Math.min(1, Media.position / Media.length) : 0 }
            }
            Txt { x: 20; y: 93; text: Media.fmt(Media.position); color: "#a1a1a6"; font.pixelSize: 11; font.features: { "tnum": 1 } }
            Txt { anchors.right: parent.right; anchors.rightMargin: 20; y: 93; text: Media.length > 0 ? "-" + Media.fmt(Media.length - Media.position) : ""; color: "#a1a1a6"; font.pixelSize: 11; font.features: { "tnum": 1 } }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: 118; spacing: 34
                component K: Item {
                    id: k
                    property string s
                    property int z2: 30
                    signal hit
                    width: 42; height: 42
                    Sym { anchors.centerIn: parent; text: k.s; size: k.z2; fill: 1; color: "white"; scale: km.pressed ? 0.84 : 1; Behavior on scale { NumberAnimation { duration: 90 } } }
                    MouseArea { id: km; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: k.hit() }
                }
                K { s: "fast_rewind"; onHit: Media.prev() }
                K { s: Media.playing ? "pause" : "play_arrow"; z2: 38; onHit: Media.toggle() }
                K { s: "fast_forward"; onHit: Media.next() }
            }
        }
    }
}
