import QtQuick
import qs.services

// The complete wallpaper: picture, clock, then the picture's subject in front of the clock.
// The desktop and the lock screen both use it, so locking and unlocking never changes the picture.
Item {
    id: view
    property bool clock: true
    property real clockT: 1                 // 0 hidden … 1 shown (animated by the owner)
    property bool playing: true
    property bool small: false              // a scaled-down preview
    property real lock: 0                   // 1 on the lock screen
    // Locked, the scene stands a little closer; unlocking lets it glide back while the clock stays where it is. The zoom is inside
    // `back` and `front`, so the glass clock bends exactly what is seen.
    readonly property real zoom: small ? 1 : 1 + 0.085 * Shell.wallT
    readonly property alias backItem: back
    readonly property alias clockItem: clk
    readonly property alias frontItem: front
    readonly property bool ready: Wall.kind !== "image" && Wall.kind !== "set" ? true : a.status === Image.Ready || b.status === Image.Ready
    // picture deleted or unreadable: Glass Hills instead of a black screen
    readonly property bool hills: Wall.kind === "hills" || Wall.setFailed || (Wall.image !== "" && (stack.flip ? b : a).status === Image.Error)
    clip: true
    property bool settled: false            // just made (the screen is being locked): everything is there at once
    Timer { interval: 600; running: true; onTriggered: view.settled = true }

    Item {
        id: back
        anchors.fill: parent
        Rectangle { anchors.fill: parent; color: "black" }
      Item {
        anchors.fill: parent; scale: view.zoom
        Hills { anchors.fill: parent; visible: view.hills }
        Loader {
            id: video
            anchors.fill: parent
            active: Wall.kind === "video"
            source: active ? "VideoWall.qml" : ""
            onLoaded: { item.path = Qt.binding(() => Wall.chosen); item.play = Qt.binding(() => view.playing); }
        }
        // two images that take turns, so a change cross-fades
        Item {
            id: stack
            anchors.fill: parent
            visible: Wall.image !== "" && !view.hills
            property bool flip: false
            readonly property string src: Wall.image
            readonly property int fade: Wall.kind === "set" ? 4000 : 700
            property bool up: false                       // the first picture is simply there; only a change cross-fades
            Component.onCompleted: up = true
            onSrcChanged: { if (src === "" || !up) return; (flip ? a : b).source = "file://" + src; flip = !flip; }
            component Pic: Image {
                property bool on: false
                property Item other
                z: on ? 1 : 0
                anchors.fill: parent
                fillMode: ({ fill: Image.PreserveAspectCrop, fit: Image.PreserveAspectFit, center: Image.Pad, stretch: Image.Stretch })[Prefs.wallFit] ?? Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Prefs.wallFit === "center" ? undefined : Qt.size(view.width, view.height)
                opacity: on ? (status === Image.Ready ? 1 : 0) : other && other.opacity < 1 ? 1 : 0      // the old picture lies below until the new one covers it
            }
            Pic { id: a; on: !stack.flip; other: b; Component.onCompleted: if (Wall.image) source = "file://" + Wall.image; Behavior on opacity { enabled: a.on; NumberAnimation { duration: b.status === Image.Ready ? stack.fade : 0; easing.type: Easing.InOutQuad } } }
            Pic { id: b; on: stack.flip; other: a; Behavior on opacity { enabled: b.on; NumberAnimation { duration: a.status === Image.Ready ? stack.fade : 0; easing.type: Easing.InOutQuad } } }
        }
      }
    }

    DepthClock {
        id: clk
        anchors.fill: parent
        back: back
        front: front
        visible: view.clock && view.clockT > 0.001
        opacity: view.clockT
        running: view.playing
        lock: view.lock
        small: view.small
    }

    Item {
        id: front
        anchors.fill: parent
        // what stands in front of the clock: the near hills, or the near part of the picture
        Hills { anchors.fill: parent; scale: view.zoom; front: true; visible: view.hills && Prefs.depthEffect && clk.visible; opacity: clk.frontT }
        Loader {
            id: cutaway
            anchors.fill: parent
            active: !view.hills && Wall.layered && clk.visible
            sourceComponent: Item {
                Item {
                    id: mapBox
                    anchors.fill: parent; visible: false
                  Image {
                    id: map
                    anchors.fill: parent; scale: view.zoom
                    source: "file://" + Wall.mask
                    fillMode: a.fillMode
                    sourceSize: a.sourceSize
                    asynchronous: true
                  }
                }
                ShaderEffectSource { id: mapTex; anchors.fill: parent; sourceItem: mapBox; visible: false }
                ShaderEffectSource { id: picTex; anchors.fill: parent; sourceItem: back; visible: false }
                ShaderEffect {
                    anchors.fill: parent
                    property var pic: picTex
                    property var map: mapTex
                    property real cut: Wall.depthCut
                    property real wNear: Wall.depthMode === "subject" ? 0 : 1
                    property real wSubject: Wall.depthMode === "near" ? 0 : 1
                    Behavior on wNear { NumberAnimation { duration: 260 } }
                    Behavior on wSubject { NumberAnimation { duration: 260 } }
                    opacity: map.status === Image.Ready ? clk.frontT : 0
                    Behavior on opacity { enabled: view.settled; NumberAnimation { duration: 500; easing.type: Easing.InOutQuad } }
                    fragmentShader: Qt.resolvedUrl("../shaders/depthcut.frag.qsb")
                }
            }
        }
    }
    Rectangle { anchors.fill: parent; color: Wall.timeTint; visible: color.a > 0 }
}
