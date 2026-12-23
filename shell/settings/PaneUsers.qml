import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    property string form: ""                 // "" | password | add | the login name to be removed
    property string said: ""
    Component.onCompleted: Machine.read()
    Connections { target: Machine; function onDone(what: string, ok: bool): void { if (ok && ["password", "add", "remove"].includes(what)) { pane.form = ""; pane.said = what === "password" ? "Your password was changed." : what === "add" ? "The account is ready. Log out to use it." : "The account was removed. Its home folder is still there."; } } }
    onFormChanged: if (form) said = ""
    readonly property var me: Machine.users.find(u => u.me)
    component Secret: SField { width: 200; input.echoMode: TextInput.Password; Component.onDestruction: input.text = "" }
    Column {
        width: parent.width; spacing: 10
        Item {
            anchors.horizontalCenter: parent.horizontalCenter; width: 96; height: 96
            ClippingRectangle {
                anchors.fill: parent; radius: 48; color: Theme.accent
                Image { id: face; anchors.fill: parent; source: Sys.avatarUrl; sourceSize: Qt.size(192, 192); fillMode: Image.PreserveAspectCrop; cache: false }
                Txt { anchors.centerIn: parent; visible: face.status !== Image.Ready; text: (Sys.userName[0] ?? "?").toUpperCase(); font.pixelSize: 40; color: "white" }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 26; color: Qt.rgba(0, 0, 0, 0.5); opacity: fm.containsMouse || drop.containsDrag ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } Txt { anchors.centerIn: parent; text: "Edit"; color: "white"; font.pixelSize: 12 } }
            }
            Rectangle { anchors.fill: parent; anchors.margins: -3; radius: width / 2; color: "transparent"; border.width: 2; border.color: Theme.accent; visible: drop.containsDrag }
            MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Machine.choosePicture() }
            DropArea { id: drop; anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (d.urls.length) { Machine.setPicture(decodeURIComponent(String(d.urls[0]).replace("file://", ""))); d.accept(); } } }
        }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Click the picture to change it, or drop one on it"; color: Theme.text2; font.pixelSize: Theme.textSm }
    }
    Group {
        title: "You"
        footer: Machine.error || pane.said
        SRow { label: "Name"; SField { width: 200; value: pane.me?.name ?? Sys.userName; onEdited: t => { if (t.trim()) Machine.setName(t); } } }
        SInfo { label: "Account name"; value: Sys.login }
        SInfo { label: "Kind"; value: pane.me?.admin ? "Administrator" : "Standard" }
        SRow { label: "Password"; SButton { text: pane.form === "password" ? "Cancel" : "Change…"; onClicked: pane.form = pane.form === "password" ? "" : "password" } }
        Loader {
            width: parent.width; active: pane.form === "password"; visible: active; height: active ? implicitHeight : 0
            sourceComponent: Column {
                id: pw
                readonly property bool ok: p1.input.text && p2.input.text && p2.input.text === p3.input.text
                Component.onCompleted: p1.input.forceActiveFocus()
                SRow { label: "Old password"; Secret { id: p1; next: p2.input } }
                SRow { label: "New password"; Secret { id: p2; next: p3.input } }
                SRow { label: "Again"; sub: p3.input.text && p2.input.text !== p3.input.text ? "Not the same yet" : ""; Secret { id: p3 } }
                SRow { label: ""; SButton { text: Machine.busy ? "Changing…" : "Change Password"; enabled: pw.ok && !Machine.busy; onClicked: Machine.setPassword(p1.input.text, p2.input.text) } }
            }
        }
    }
    Group {
        title: "Other People"
        footer: "Everyone gets a home folder and settings of their own. An administrator may install software and change the system."
        SRow { visible: Machine.users.length < 2; label: "Nobody else"; enabled: false }
        Repeater {
            model: Machine.users.filter(u => !u.me)
            Column {
                id: u
                required property var modelData
                width: parent.width
                SRow {
                    label: u.modelData.name; sub: u.modelData.login; icon: "person"; iconColor: "#8e8e93"; enabled: !Machine.busy
                    Row { spacing: 10; Txt { anchors.verticalCenter: parent.verticalCenter; text: "Administrator"; color: Theme.text2 } Toggle { anchors.verticalCenter: parent.verticalCenter; checked: u.modelData.admin; onToggled: v => Machine.setAdmin(u.modelData.login, v) }
                        SButton { text: pane.form === u.modelData.login ? "Cancel" : "Remove…"; onClicked: pane.form = pane.form === u.modelData.login ? "" : u.modelData.login } }
                }
                SRow { visible: pane.form === u.modelData.login; label: "Remove " + u.modelData.name + "?"; sub: "Their files stay in " + u.modelData.home; SButton { text: "Remove Account"; onClicked: Machine.removeUser(u.modelData.login) } }
            }
        }
        SRow { label: ""; SButton { text: pane.form === "add" ? "Cancel" : "Add Account…"; onClicked: pane.form = pane.form === "add" ? "" : "add" } }
        Loader {
            width: parent.width; active: pane.form === "add"; visible: active; height: active ? implicitHeight : 0
            sourceComponent: Column {
                id: add
                property bool admin: false
                readonly property string login: lf.input.text.trim()
                readonly property bool taken: Machine.users.some(x => x.login === login)
                readonly property bool ok: nf.input.text.trim() && Machine.goodLogin.test(login) && !taken && a1.input.text && a1.input.text === a2.input.text
                Component.onCompleted: nf.input.forceActiveFocus()
                SRow { label: "Name"; SField { id: nf; width: 200; next: lf.input; onEdited: t => { if (!lf.input.text) lf.value = t.normalize("NFD").toLowerCase().replace(/[^a-z0-9]/g, "").replace(/^\d+/, "").slice(0, 30); } } }
                SRow { label: "Account name"; sub: add.taken ? "Already in use" : add.login && !Machine.goodLogin.test(add.login) ? "Small letters, digits, - and _ only" : ""; SField { id: lf; width: 200; next: a1.input } }
                SRow { label: "Password"; Secret { id: a1; next: a2.input } }
                SRow { label: "Again"; sub: a2.input.text && a1.input.text !== a2.input.text ? "Not the same yet" : ""; Secret { id: a2 } }
                SToggle { label: "Administrator"; checked: add.admin; onToggled: v => add.admin = v }
                SRow { label: ""; SButton { text: Machine.busy ? "Adding…" : "Add Account"; enabled: add.ok && !Machine.busy; onClicked: Machine.addUser(add.login, nf.input.text, a1.input.text, add.admin) } }
            }
        }
    }
}
