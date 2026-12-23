import QtQuick
import qs.services
import qs.clock

// A screen saver. The overlay (modules/Saver.qml), the lock screen and the previews in System Settings show the same item.
Item {
    id: v
    property string kind: "silk"
    property bool running: true
    property bool small: false
    clip: true
    readonly property real t: Saver.t
    Loader {
        anchors.fill: parent
        sourceComponent: ({ silk: silk, drops: drops, hills: hills, flip: flip, photos: photos })[v.kind] ?? silk
    }
    Component { id: silk; ShaderEffect { property vector2d size: Qt.vector2d(width, height); property real t: v.t; fragmentShader: Qt.resolvedUrl("../shaders/silk.frag.qsb") } }
    Component {
        id: drops
        Item {
            WallView { id: w; anchors.fill: parent; clock: false; small: true; playing: v.running; visible: false }
            ShaderEffectSource { id: tex; sourceItem: w; anchors.fill: parent; visible: false; hideSource: true }
            ShaderEffect { anchors.fill: parent; property var back: tex; property vector2d size: Qt.vector2d(width, height); property real t: v.t; fragmentShader: Qt.resolvedUrl("../shaders/drops.frag.qsb") }
        }
    }
    // a whole day in four minutes, from the hour it is now
    Component { id: hills; Hills { pal: Wall.paletteAt((Saver.hour + v.t / 10) % 24) } }
    Component {
        id: flip
        Rectangle {
            color: "black"
            Face {
                id: face
                face: "flip"; em: parent.height * 0.42; ink: "#f2f2f4"; motion: v.running; areaW: parent.width; areaH: parent.height
                t: Clocks.parts(Saver.date)
                x: (parent.width - implicitWidth) / 2 + (v.small ? 0 : parent.width * 0.05 * Math.sin(v.t / 41)); y: (parent.height - implicitHeight) / 2 + (v.small ? 0 : parent.height * 0.10 * Math.sin(v.t / 29))      // no pixel is lit for ever
            }
        }
    }
    // the wallpapers, each one slowly coming closer or moving past
    Component {
        id: photos
        Rectangle {
            id: ph
            color: "black"
            readonly property var pool: Wall.list.filter(f => /\.(jpe?g|png|webp)$/i.test(f))
            readonly property int span: 11
            readonly property int n: Math.floor(v.t / span)
            component Pic: Image {
                property int k: 0
                readonly property real p: Math.max(0, Math.min(1, (v.t - k * ph.span) / (ph.span + 2)))
                anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                source: k >= 0 && ph.pool.length ? "file://" + ph.pool[(k * 7 + Saver.seed) % ph.pool.length] : ""
                sourceSize: Qt.size(v.width * 1.2, v.height * 1.2)
                scale: k % 2 ? 1.16 - 0.14 * p : 1.02 + 0.14 * p
                transform: Translate { x: (k % 3 - 1) * 0.03 * v.width * (p - 0.5); y: ((k * 5) % 3 - 1) * 0.02 * v.height * (p - 0.5) }
            }
            Pic { k: ph.n % 2 ? ph.n - 1 : ph.n; z: ph.n % 2 ? 0 : 1; opacity: ph.n % 2 ? 1 : ph.n === 0 ? 1 : Math.min(1, (v.t - ph.n * ph.span) / 1.8) }
            Pic { k: ph.n % 2 ? ph.n : ph.n - 1; z: ph.n % 2 ? 1 : 0; opacity: ph.n % 2 ? Math.min(1, (v.t - ph.n * ph.span) / 1.8) : 1; visible: k >= 0 }
        }
    }
    // the time, for those who like to see it
    Txt {
        visible: Prefs.saverClock && v.kind !== "flip" && !v.small
        x: 46; anchors.bottom: parent.bottom; anchors.bottomMargin: 38
        text: Qt.formatTime(Saver.date, Prefs.clock24h ? "HH:mm" : "h:mm AP").replace(/ [AP]M/i, ""); color: Qt.rgba(1, 1, 1, 0.92)
        font.family: Theme.display; font.pixelSize: 54; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
    }
}
