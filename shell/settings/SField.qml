import QtQuick
import qs.services
import qs.widgets

// A plain text field for settings lists. `edited` comes on ↩ or when the focus leaves, if the text changed.
Rectangle {
    id: t
    property string value: ""
    property string placeholder: ""
    readonly property alias input: f
    signal edited(string text)
    property Item next: null                 // where ↩ and ⇥ lead
    width: 180; height: 24; radius: 6
    color: Theme.dark ? Qt.rgba(0, 0, 0, 0.25) : "white"
    border.width: 1; border.color: f.activeFocus ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.14))
    onValueChanged: if (f.text !== value) f.text = value
    Component.onCompleted: f.text = value
    TextInput {
        id: f
        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
        font.family: Theme.font; font.pixelSize: Theme.textMd; color: Theme.text; selectionColor: Theme.accent
        KeyNavigation.tab: t.next
        onAccepted: if (t.next) t.next.forceActiveFocus()
        onEditingFinished: if (text !== t.value) t.edited(text)
        Txt { anchors.fill: parent; visible: f.text === ""; text: t.placeholder; color: Theme.text3; elide: Text.ElideRight }
    }
}
