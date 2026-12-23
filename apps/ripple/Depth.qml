import QtQuick
import Kit
// Depth wallpaper maker: any picture → a wallpaper whose near parts stand in front of the clock.
Sheet {
    id: s
    property var win
    property string image: ""
    property string map: ""
    property var info: null
    property string mode: "near"
    property real cut: 0.5
    property bool busy: false
    w: 760; title: "Depth Wallpaper"
    function make(path) { image = path; map = ""; info = null; busy = true; open = true; Rip.makeDepth(path); }
    function auto_() { mode = info.mode; cut = info.cut; }
    Connections { target: Rip; function onDepthReady(img, m, i) { if (img !== s.image) return; s.busy = false; s.map = m; s.info = m ? i : null; if (m) s.auto_(); } }
    Item {
        id: view
        width: parent.width; height: Math.round(width * 9 / 16)
        Rectangle { anchors.fill: parent; radius: 10; color: "black" }
        Item {
            id: pic
            anchors.fill: parent; clip: true
            Image { id: im; anchors.fill: parent; source: s.image ? "file://" + encodeURI(s.image).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(1520, 855) }
        }
        Column {
            id: clock
            property real at: 0.12
            anchors.horizontalCenter: parent.horizontalCenter; y: view.height * at; opacity: 0.94
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(new Date(), "dddd d MMMM"); color: "white"; font.family: "Inter Display"; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(new Date(), Theme.p.clock24h ? "HH:mm" : "h:mm AP").replace(/ .*/, ""); color: "white"; font.family: "Inter Display"; font.pixelSize: 118; font.weight: Font.DemiBold; lineHeight: 0.86 }
        }
        Image { id: mapI; anchors.fill: parent; source: s.map ? "file://" + s.map : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: im.sourceSize; visible: false }
        ShaderEffectSource { id: picT; anchors.fill: parent; sourceItem: pic; visible: false }
        ShaderEffectSource { id: mapT; anchors.fill: parent; sourceItem: mapI; visible: false }
        ShaderEffect {
            anchors.fill: parent; visible: s.map !== "" && mapI.status === Image.Ready
            property var pic: picT
            property var map: mapT
            property real cut: s.cut
            property real wNear: s.mode === "subject" ? 0 : 1
            property real wSubject: s.mode === "near" ? 0 : 1
            Behavior on wNear { NumberAnimation { duration: Theme.med } }
            Behavior on wSubject { NumberAnimation { duration: Theme.med } }
            fragmentShader: "file://" + Os.home + "/.config/hypr/rices/macos/shell/shaders/depthcut.frag.qsb"
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.SizeVerCursor; property real y0; property real a0; onPressed: m => { y0 = m.y; a0 = clock.at; } onPositionChanged: m => clock.at = Math.max(0.02, Math.min(0.7, a0 + (m.y - y0) / height)) }
        Rectangle {
            anchors.centerIn: parent; visible: s.busy || !s.busy && s.image !== "" && s.map === ""
            width: bt.implicitWidth + 56; height: 38; radius: 19; color: Qt.rgba(0, 0, 0, 0.66)
            Sym { id: sp; x: 14; anchors.verticalCenter: parent.verticalCenter; text: s.busy ? "progress_activity" : "error"; size: 18; color: "white"; RotationAnimator on rotation { running: s.busy && s.visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
            Txt { id: bt; x: 40; height: 38; color: "white"; text: s.busy ? "Measuring depth on this computer…" : "This picture couldn’t be read" }
        }
    }
    Item {
        width: parent.width; height: 30; enabled: s.map !== ""; opacity: enabled ? 1 : 0.4
        Segmented { id: sg; anchors.verticalCenter: parent.verticalCenter; value: s.mode; onPicked: v => s.mode = v; options: s.info?.subject ? [{ value: "near", label: "Near" }, { value: "subject", label: "Subject" }, { value: "both", label: "Both" }] : [{ value: "near", label: "Near" }] }
        Txt { x: sg.width + 18; height: 30; text: "In front"; color: Theme.text2; visible: s.mode !== "subject" }
        Slide { x: sg.width + 78; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 104; visible: s.mode !== "subject"; from: 0.02; to: 0.98; value: 1 - s.cut; onMoved: v => s.cut = 1 - v }
        Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Automatic"; onClicked: s.auto_() }
    }
    Item {
        width: parent.width; height: 30
        Txt { height: 30; width: parent.width - 260; color: Theme.text2; font.pixelSize: 12; text: "Drag the clock in the preview to try other heights" }
        Row {
            anchors.right: parent.right; spacing: 8
            Btn { text: "Cancel"; onClicked: s.close() }
            Btn { text: "Use as Wallpaper"; primary: true; enabled: s.map !== ""; onClicked: { Os.shell(["wall", "layers", s.image, s.mode, String(Math.round(s.cut * 100) / 100)]); s.close(); s.win.toast("It’s on your desktop and lock screen"); } }
        }
    }
}
