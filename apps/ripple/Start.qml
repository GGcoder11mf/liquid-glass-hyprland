import QtQuick
import Kit
// new tab: favourites, most visited, privacy report
Flickable {
    id: s
    required property var win
    required property var tab
    contentHeight: col.height + 80; boundsBehavior: Flickable.StopAtBounds; clip: true
    property var often: []
    function load() { often = win.secret ? [] : Rip.top(12); }
    Component.onCompleted: load()
    Connections { target: Rip; function onHistoryChanged() { s.load(); } }
    component Tile: Hover {
        id: ti
        property var d
        property bool mark
        width: 104; height: 104; radius: 14
        onClicked: m => m.modifiers & Qt.ControlModifier ? s.win.add(d.url, { bg: true }) : s.tab.go(d.url)
        onMiddleClicked: s.win.add(d.url, { bg: true })
        onRightClicked: s.win.menu.popup([{ text: "Open in New Tab", icon: "tab", action: () => s.win.add(ti.d.url, { bg: true }) }, { sep: true }, { text: ti.mark ? "Remove Bookmark" : "Don’t Show Here", icon: "close", action: () => ti.mark ? Rip.unbookmark(ti.d.url) : Rip.forgetTop(ti.d.host) }])
        Rectangle { id: sq; x: 22; y: 8; width: 60; height: 60; radius: 15; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.9); border.width: 1; border.color: Theme.separator; scale: ti.pressed ? 0.93 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } } Favicon { anchors.centerIn: parent; size: 32; icon: ti.d.icon || ""; host: String(ti.d.url).replace(/^[a-z]+:\/\/([^\/:]+).*/, "$1") } }
        Txt { y: 74; x: 4; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: ti.d.title || ti.d.url; font.pixelSize: 11 }
    }
    component Head: Txt { font.pixelSize: 17; font.weight: Font.Bold; height: 34 }
    Column {
        id: col
        width: Math.min(6 * 112, s.width - 48); anchors.horizontalCenter: parent.horizontalCenter; y: Math.max(36, (s.height - height) * 0.3); spacing: 6
        Column { visible: s.win.secret; width: parent.width; spacing: 8; bottomPadding: 16; Sym { text: "domino_mask"; size: 44; color: Theme.accents.purple } Txt { text: "Private Window"; font.pixelSize: 24; font.weight: Font.Bold } Txt { width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.text2; text: "Pages, searches and cookies from this window are forgotten when the last private window closes. Downloads and bookmarks stay. Websites and your internet provider can still see you." } }
        Head { visible: fav.count > 0; text: "Favourites" }
        Flow { width: parent.width; spacing: 8; Repeater { id: fav; model: Rip.bookmarks.slice(0, 18); Tile { required property var modelData; d: modelData; mark: true } } }
        Head { visible: s.often.length > 0; text: "Frequently Visited"; topPadding: 6 }
        Flow { width: parent.width; spacing: 8; Repeater { model: s.often; Tile { required property var modelData; d: modelData; mark: false } } }
        Column { visible: !fav.count && !s.often.length && !s.win.secret; width: parent.width; spacing: 10; Image { source: "qrc:/qt/qml/Ripple/logo.svg"; sourceSize: Qt.size(96, 96); width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter } Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Welcome to Ripple"; font.pixelSize: 24; font.weight: Font.Bold } Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.text2; text: "Type an address or a search above. Sites you visit often will appear here." } Btn { visible: Rip.importable.length > 0; anchors.horizontalCenter: parent.horizontalCenter; text: "Bring Bookmarks and History…"; onClicked: s.win.prefs("import") } }
        Rectangle { width: parent.width; height: 58; radius: 14; color: Theme.fill; visible: !s.win.secret; Sym { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "shield"; fill: 1; size: 24; color: Rip.blocking ? Theme.green : Theme.text3 } Txt { x: 54; y: 10; text: "Privacy Report"; font.weight: Font.DemiBold } Txt { x: 54; y: 30; color: Theme.text2; font.pixelSize: 12; text: Rip.blocking ? s.win.app.cut.toLocaleString(Qt.locale(), "f", 0) + " ads and trackers blocked" : "The content blocker is off" } }
    }
}
