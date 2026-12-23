import QtQuick
// Fonts first: the clock measures its digits when it is built.
Rectangle {
    id: root
    width: 1920; height: 1080; color: "black"
    LayoutMirroring.enabled: false
    component F: FontLoader { }
    F { id: f0; source: "ui/fonts/InterVariable.ttf" }
    F { id: f1; source: "ui/fonts/InterDisplay-Regular.ttf" }
    F { source: "ui/fonts/InterDisplay-Thin.ttf" }
    F { source: "ui/fonts/InterDisplay-ExtraLight.ttf" }
    F { source: "ui/fonts/InterDisplay-Light.ttf" }
    F { source: "ui/fonts/InterDisplay-Medium.ttf" }
    F { source: "ui/fonts/InterDisplay-SemiBold.ttf" }
    F { source: "ui/fonts/InterDisplay-Bold.ttf" }
    F { source: "ui/fonts/InterDisplay-ExtraBold.ttf" }
    F { source: "ui/fonts/InterDisplay-Black.ttf" }
    F { source: "ui/fonts/Symbols.ttf" }
    Loader { id: pretty; anchors.fill: parent; focus: true; active: f0.status !== FontLoader.Loading && f1.status !== FontLoader.Loading; source: "ui/Login.qml" }

    // If the glass version can't be shown for any reason, this plain one still lets you in.
    Column {
        visible: pretty.status === Loader.Error
        anchors.centerIn: parent; spacing: 12
        Text { color: "white"; font.pixelSize: 18; text: userModel.lastUser || "Name, then password" }
        Rectangle { visible: !userModel.lastUser; width: 260; height: 36; radius: 18; color: "#333"; TextInput { id: who; anchors.fill: parent; anchors.margins: 10; color: "white"; KeyNavigation.tab: pw } }
        Rectangle { width: 260; height: 36; radius: 18; color: "#333"; TextInput { id: pw; anchors.fill: parent; anchors.margins: 10; color: "white"; echoMode: TextInput.Password; onAccepted: { sddm.login(userModel.lastUser || who.text, text, Math.max(0, sessionModel.lastIndex)); text = ""; } } }
        onVisibleChanged: if (visible) pw.forceActiveFocus()
    }
}
