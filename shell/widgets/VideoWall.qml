import QtQuick
import QtMultimedia

// Live wallpaper: muted, looping, paused when nobody can see it.
Item {
    id: root
    property string path: ""
    property bool play: true
    property alias position: mp.position
    function seek(ms: int): void { mp.position = ms; }
    MediaPlayer {
        id: mp
        source: root.path ? "file://" + root.path : ""
        videoOutput: vo
        loops: MediaPlayer.Infinite
        onSourceChanged: if (root.play) play()
        Component.onCompleted: { if (root.play) play(); else { play(); pause(); } }
    }
    onPlayChanged: play ? mp.play() : mp.pause()
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
}
