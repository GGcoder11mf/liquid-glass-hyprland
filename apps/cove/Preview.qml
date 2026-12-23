import QtQuick
import QtMultimedia
import org.kde.syntaxhighlighting
import Kit
// Shows any file. details: facts under (or beside) the picture. play: start media at once.
Item {
    id: p
    property string path: ""
    property bool details: false
    property bool side: false
    property bool play: false
    property bool big: false
    readonly property var st: path && !path.includes("tag:") ? Fs.stat(path) : ({})
    readonly property string kind: st.isDir ? "folder" : st.kind ?? ""
    property var facts: []
    property real folderBytes: -1
    readonly property bool textual: kind === "text" || kind === "code" || (kind === "app")
    onPathChanged: { facts = []; folderBytes = -1; later.restart(); }
    Component.onCompleted: later.restart()
    Timer {
        id: later; interval: 120
        onTriggered: {
            const want = p.path;
            if (!want || !p.st.name) return;
            if (["image", "video", "audio", "pdf"].includes(p.kind)) Fs.media(want, p.kind, r => { if (p.path === want) p.facts = r; });
            if (p.kind === "folder" && (p.details || p.big)) Fs.folderSize([want], (b, f, d) => { if (p.path === want) { p.folderBytes = b; p.facts = [{ k: "Contains", v: f.toLocaleString(Qt.locale(), "f", 0) + " files, " + Math.max(0, d - 1).toLocaleString(Qt.locale(), "f", 0) + " folders" }]; } });
        }
    }
    Item {
        id: stage
        anchors { left: parent.left; top: parent.top }
        width: p.details && p.side ? parent.width - 250 : parent.width
        height: p.details && !p.side ? Math.max(120, parent.height - info.implicitHeight - 14) : parent.height
        Loader {
            anchors.fill: parent
            active: p.path !== ""
            sourceComponent: p.kind === "image" ? (p.st.mime === "image/gif" ? gif : image) : p.kind === "video" || p.kind === "audio" ? media : p.textual ? text : p.kind === "archive" ? archive : p.kind === "font" ? font : plain
        }
    }
    Component { id: gif; AnimatedImage { source: "file://" + encodeURI(p.path).replace(/#/g, "%23").replace(/\?/g, "%3F"); fillMode: Image.PreserveAspectFit; asynchronous: true; autoTransform: true; cache: false; playing: visible && Window.window?.visible === true } }
    Component {
        id: image
        Item {
            Image { id: low; anchors.fill: parent; source: p.st.thumb ?? ""; sourceSize: Qt.size(512, 512); asynchronous: true; fillMode: Image.PreserveAspectFit; visible: hi.status !== Image.Ready && hi.status !== Image.Null }
            Image {
                id: hi
                anchors.centerIn: parent
                readonly property real k: Math.min(parent.width / Math.max(1, implicitWidth), parent.height / Math.max(1, implicitHeight), p.st.mime?.includes("svg") ? 99 : 1)
                width: implicitWidth * k; height: implicitHeight * k
                source: "file://" + encodeURI(p.path).replace(/#/g, "%23").replace(/\?/g, "%3F"); asynchronous: true; autoTransform: true; mipmap: true; smooth: true
                sourceSize.width: 2400
                onStatusChanged: if (status === Image.Error) low.visible = true
            }
        }
    }
    Component {
        id: media
        Item {
            id: md
            readonly property bool vid: p.kind === "video"
            function hms(ms) { const s = Math.floor(ms / 1000), h = Math.floor(s / 3600), z = n => (n < 10 ? "0" : "") + n; return (h ? h + ":" + z(Math.floor(s / 60) % 60) : Math.floor(s / 60)) + ":" + z(s % 60); }
            MediaPlayer {
                id: mp
                source: "file://" + encodeURI(p.path).replace(/#/g, "%23").replace(/\?/g, "%3F")
                audioOutput: AudioOutput { volume: Os.setting("volume", 0.8) }
                videoOutput: vo
                Component.onCompleted: if (p.play) play()
                onSourceChanged: if (p.play) play()
            }
            FileIcon { visible: !md.vid || mp.playbackState === MediaPlayer.StoppedState; anchors.centerIn: parent; anchors.verticalCenterOffset: -16; width: Math.min(parent.width, parent.height - 60, md.vid ? 2000 : 300); height: width; icon: p.st.icon ?? ""; look: p.st.look ?? ""; thumb: p.st.thumb ?? ""; px: 512 }
            VideoOutput { id: vo; anchors { fill: parent; bottomMargin: 0 } visible: md.vid && mp.playbackState !== MediaPlayer.StoppedState }
            Rectangle {
                anchors { bottom: parent.bottom; bottomMargin: 8; horizontalCenter: parent.horizontalCenter }
                width: Math.min(parent.width - 16, 420); height: 36; radius: 18; color: Qt.rgba(0, 0, 0, 0.55); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
                Row {
                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 6 } spacing: 8
                    IconBtn { radius: 14; icon: mp.playbackState === MediaPlayer.PlayingState ? "pause" : "play_arrow"; fill: 1; ink: "white"; size: 22; onClicked: mp.playbackState === MediaPlayer.PlayingState ? mp.pause() : mp.play() }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: md.hms(mp.position); color: "white"; font.pixelSize: 11; width: 38 }
                }
                Slide { anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 90; right: parent.right; rightMargin: 58 } value: mp.duration > 0 ? mp.position / mp.duration : 0; onMoved: v => { if (mp.playbackState === MediaPlayer.StoppedState) mp.pause(); mp.position = v * mp.duration; } }
                Txt { anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 14 } text: md.hms(mp.duration); color: "white"; font.pixelSize: 11 }
            }
        }
    }
    Component {
        id: text
        Rectangle {
            radius: 8; color: Theme.dark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.8); border.width: 1; border.color: Theme.separator; clip: true
            property string shown: ""
            property string from: p.path
            onFromChanged: load()
            Component.onCompleted: load()
            function load() { const w = from; if (w) Fs.head(w, 200000, (t, bin) => { if (w === p.path) shown = bin ? "This file isn’t text." : t; }); }
            Flickable {
                id: tf
                anchors { fill: parent; margins: 1 }
                contentWidth: width; contentHeight: te.height; boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: te
                    width: tf.width; padding: 12; readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText
                    text: parent.parent.parent.shown; wrapMode: TextEdit.Wrap
                    font.family: Theme.mono; font.pixelSize: p.big ? 13 : 11; color: Theme.text; selectionColor: Theme.accent
                }
                SyntaxHighlighter { textEdit: te; repository: Repository; definition: Repository.definitionForFileName(p.path); theme: Repository.theme(Theme.dark ? "GitHub Dark" : "GitHub Light") }
            }
            Scroll { view: tf }
        }
    }
    Component {
        id: archive
        Rectangle {
            id: ar
            radius: 8; color: Theme.fill; clip: true
            property var names: []
            property int total: 0
            property string from: p.path
            onFromChanged: load()
            Component.onCompleted: load()
            function load() { const w = from; if (w) Fs.listArchive(w, (n, t) => { if (w === p.path) { names = n; total = t; } }); }
            Txt { x: 12; y: 8; text: ar.total + (ar.total === 1 ? " item" : " items") + " inside"; font.weight: Font.DemiBold }
            ListView { id: al; anchors { fill: parent; topMargin: 32; bottomMargin: 6 } model: ar.names; clip: true; boundsBehavior: Flickable.StopAtBounds; delegate: Item { required property string modelData; width: al.width; height: 21; Sym { x: 12; size: 14; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.endsWith("/") ? "folder" : "draft"; color: Theme.text2 } Txt { x: 32; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData; font.pixelSize: 12; elide: Text.ElideMiddle } } }
            Scroll { view: al; anchors.topMargin: 32 }
        }
    }
    Component {
        id: font
        Column {
            spacing: 14
            FontLoader { id: fl; source: "file://" + encodeURI(p.path) }
            Repeater { model: [48, 28, 18, 13]; Text { required property int modelData; width: parent.width; font.family: fl.name; font.pixelSize: modelData; color: Theme.text; wrapMode: Text.Wrap; text: modelData === 48 ? fl.name : modelData === 28 ? "ABCDEFGHIJKLM\nabcdefghijklm 0123456789" : "The quick brown fox jumps over the lazy dog. 0123456789 &?!@" } }
        }
    }
    Component { id: plain; Item { FileIcon { anchors.centerIn: parent; width: Math.min(parent.width, parent.height, p.big || p.side ? 300 : 180); height: width; icon: p.st.icon ?? ""; thumb: p.kind === "folder" ? "" : p.st.thumb ?? ""; px: 512 } } }
    // PDF, documents and everything else show their first page or icon through `plain`

    Column {
        id: info
        visible: p.details && !!p.st.name
        anchors { right: parent.right; bottom: p.side ? undefined : parent.bottom; top: p.side ? parent.top : undefined }
        width: p.side ? 236 : parent.width
        spacing: 3
        Txt { width: parent.width; text: p.st.name ?? ""; font.pixelSize: 15; font.weight: Font.Bold; wrapMode: Text.WrapAnywhere; maximumLineCount: 3 }
        Txt { width: parent.width; text: (p.st.comment ?? "") + " — " + (p.st.isDir ? (p.folderBytes < 0 ? "…" : Os.bytes(p.folderBytes)) : Os.bytes(p.st.size ?? 0)); color: Theme.text2; font.pixelSize: 12 }
        Item { width: 1; height: 6 }
        Repeater {
            model: p.facts.concat([{ k: "Created", v: p.st.btime ? p.st.btime.toLocaleString(Qt.locale(), Locale.ShortFormat) : "" }, { k: "Modified", v: p.st.mtime ? p.st.mtime.toLocaleString(Qt.locale(), Locale.ShortFormat) : "" }]).concat(p.st.tags && p.st.tags.length ? [{ k: "Tags", v: p.st.tags.join(", ") }] : [])
            Item { required property var modelData; width: info.width; height: 20; Txt { text: parent.modelData.k; color: Theme.text2; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter } Txt { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: parent.width * 0.64; horizontalAlignment: Text.AlignRight; text: parent.modelData.v; font.pixelSize: 12 } Rectangle { width: parent.width; height: 1; color: Theme.separator } }
        }
    }
}
