import QtQuick
import Kit
// Colour and symbol of a folder. Kept in the folder itself, so it survives moving and renaming.
Sheet {
    id: s
    required property var win
    property var list: []
    property string tone
    property string mark
    readonly property var marks: ["star", "favorite", "bolt", "code", "music_note", "movie", "photo_camera", "sports_esports", "school", "work", "home", "flight", "restaurant", "pets", "brush", "terminal"]
    readonly property var emoji: ["🎮", "🎵", "🎬", "📷", "📚", "💼", "🏠", "✈️", "🍕", "🐱", "🎨", "🚀", "⭐", "❤️", "🔥", "🎄"]
    title: "Customize Folder"; w: 440
    function show(l) { list = l; const k = (Fs.stat(l[0]).look ?? "").split("|"); tone = k[0] ?? ""; mark = k[1] ?? ""; open = true; }
    function put(t, m) { tone = t; mark = m; if (!Fs.setLook(list, t || m ? t + "|" + m : "")) win.say("This place can’t remember a folder’s look"); win.looked(); }
    onDismissed: win.pane.focusView()
    FileIcon { id: big; anchors.horizontalCenter: parent.horizontalCenter; width: 104; height: 104; icon: s.open || s.t > 0 ? Fs.stat(s.list[0] ?? "/").icon ?? "folder" : "folder"; look: s.tone || s.mark ? s.tone + "|" + s.mark : "" }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
        Repeater {
            model: [""].concat(Object.keys(big.looks))
            Rectangle {
                required property string modelData
                width: 24; height: 24; radius: 12
                color: modelData ? big.looks[modelData] : "transparent"
                border.width: modelData ? 0 : 1.5; border.color: Theme.text3
                Sym { visible: !parent.modelData; anchors.centerIn: parent; text: "block"; size: 16; color: Theme.text3 }
                Rectangle { anchors.centerIn: parent; width: 32; height: 32; radius: 16; color: "transparent"; border.width: 2; border.color: Theme.accent; visible: s.tone === parent.modelData }
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: s.put(parent.modelData, s.mark) }
            }
        }
    }
    component Pick: Rectangle {
        property string m
        width: 40; height: 36; radius: 9
        color: s.mark === m && m ? Qt.alpha(Theme.accent, 0.35) : pm.containsMouse ? Theme.fill : "transparent"
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.put(s.tone, s.mark === parent.m ? "" : parent.m) }
    }
    Grid {
        anchors.horizontalCenter: parent.horizontalCenter; columns: 8; columnSpacing: 8; rowSpacing: 4
        Repeater { model: s.marks; Pick { required property string modelData; m: modelData; Sym { anchors.centerIn: parent; text: parent.modelData; size: 21; fill: 1; color: Theme.text } } }
        Repeater { model: s.emoji; Pick { required property string modelData; m: modelData; Text { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 20; font.family: "Noto Color Emoji" } } }
    }
    Item {
        width: parent.width; height: 30
        Btn { text: "Plain Folder"; onClicked: s.put("", "") }
        Btn { anchors.right: parent.right; text: "Done"; primary: true; onClicked: s.close() }
    }
}
