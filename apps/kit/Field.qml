import QtQuick
// text field with an optional icon, placeholder and clear button
Rectangle {
    id: f
    property alias text: t.text
    property alias input: t
    property string placeholder: ""
    property string icon: ""
    property bool clearable: false
    property bool secret: false
    signal accepted
    signal escaped
    implicitWidth: 200; implicitHeight: 28
    radius: height / 2                      // capsules, as in macOS 26
    color: t.activeFocus ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.85)) : Theme.fill
    border.width: t.activeFocus ? 2 : 0
    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.65)
    Sym { id: ic; visible: f.icon !== ""; x: 9; anchors.verticalCenter: parent.verticalCenter; text: f.icon; size: 16; color: Theme.text2 }
    TextInput {
        id: t
        anchors { fill: parent; leftMargin: f.icon ? 30 : 12; rightMargin: clr.visible ? 28 : 12 }
        verticalAlignment: TextInput.AlignVCenter
        font.family: Theme.font; font.pixelSize: Theme.md
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
        selectByMouse: true; clip: true; activeFocusOnTab: true
        echoMode: f.secret ? TextInput.Password : TextInput.Normal
        renderType: Text.NativeRendering
        onAccepted: f.accepted()
        Keys.onEscapePressed: { if (f.clearable && text) text = ""; else f.escaped(); }
        HoverHandler { cursorShape: Qt.IBeamCursor }
        Txt { anchors.fill: parent; visible: t.text === "" && !t.preeditText; text: f.placeholder; color: Theme.text3 }
    }
    Sym { id: clr; visible: f.clearable && t.text !== ""; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } text: "cancel"; fill: 1; size: 15; color: Theme.text2; MouseArea { anchors.fill: parent; onClicked: { t.text = ""; t.forceActiveFocus(); } } }
}
