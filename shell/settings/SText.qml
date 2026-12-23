import QtQuick
import qs.services
import qs.widgets

// Row with a text field bound to Prefs[key] (applied on ↩ or when focus leaves).
SRow {
    id: t
    property string key: ""
    property string placeholder: ""
    Rectangle {
        width: 180; height: 24; radius: 6
        color: Theme.dark ? Qt.rgba(0, 0, 0, 0.25) : "white"
        border.width: 1
        border.color: f.activeFocus ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.14))
        TextInput {
            id: f
            anchors.fill: parent
            anchors.leftMargin: 8; anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            font.family: Theme.font
            font.pixelSize: Theme.textMd
            color: Theme.text
            clip: true
            text: t.key ? Prefs[t.key] : ""
            onEditingFinished: if (t.key && Prefs[t.key] !== text) Prefs[t.key] = text
            Txt { anchors.fill: parent; visible: f.text === "" && !f.activeFocus; text: t.placeholder; color: Theme.text3 }
        }
    }
}
