import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// Names, and what is kept in the Dock.
Column {
    id: pane
    spacing: 22
    property string filter: ""
    property bool onlyHidden: false
    Component.onCompleted: { if (Shell.settingsFind) q.text = Shell.settingsFind; Shell.settingsFind = ""; }
    Group {
        title: "Names"
        footer: "Spotlight still finds an app by its original name."
        SToggle { label: "Apple names for basic apps"; sub: "Files, Safari, Photos, Notes, Mail, Calculator…"; key: "iosNames" }
        SRow { label: "Your own names"; sub: Object.keys(Prefs.appNames).length + " changed"; enabled: Object.keys(Prefs.appNames).length > 0; SButton { text: "Clear"; onClicked: Prefs.appNames = {} } }
    }
    Group {
        title: "All Apps"
        footer: "Click a name to change it; clear it to get the original back. The eye hides an app from Launchpad and lists; typing its name still finds it, and nothing is uninstalled. The switch keeps an app in the Dock."
        SRow {
            label: "Hidden apps"; sub: Apps.every.filter(e => Apps.hidden(e.id)).length + " of " + Apps.every.length
            Row { spacing: 8; SButton { text: pane.onlyHidden ? "All Apps" : "Show Hidden"; onClicked: pane.onlyHidden = !pane.onlyHidden } SButton { text: "Unhide All"; enabled: Prefs.hiddenApps.length > 0; onClicked: Prefs.hiddenApps = [] } }
        }
        Item {
            width: parent.width; height: 42
            Rectangle {
                x: 10; y: 8; width: parent.width - 20; height: 26; radius: 7
                color: Theme.fill
                Sym { x: 7; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 15; color: Theme.text2 }
                TextInput {
                    id: q
                    anchors.fill: parent; anchors.leftMargin: 28; anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.font; font.pixelSize: Theme.textMd; color: Theme.text; clip: true
                    onTextChanged: pane.filter = text
                    Txt { anchors.fill: parent; visible: q.text === ""; text: "Search apps"; color: Theme.text3 }
                }
            }
        }
        ListView {
            width: parent.width; height: 420; clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: (pane.filter ? Apps.every.filter(e => (Apps.label(e) + " " + e.name).toLowerCase().includes(pane.filter.trim().toLowerCase())) : Apps.every).filter(e => !pane.onlyHidden || Apps.hidden(e.id))
            delegate: Item {
                id: row
                required property var modelData
                width: ListView.view.width; height: 44
                Rectangle { x: 12; width: parent.width - 24; height: 1; color: Theme.separator }
                readonly property bool off: Apps.hidden(modelData.id)
                IconImage { opacity: row.off ? 0.45 : 1; x: 12; anchors.verticalCenter: parent.verticalCenter; implicitSize: 28; source: Apps.icon(row.modelData.id); asynchronous: true }
                TextInput {
                    id: nm
                    x: 50; y: orig.visible ? 5 : 13; width: row.width - 170; opacity: row.off ? 0.55 : 1
                    font.family: Theme.font; font.pixelSize: Theme.textMd; color: Theme.text; clip: true; selectByMouse: true
                    text: Apps.label(row.modelData)
                    onEditingFinished: {
                        const std = Apps.alias[row.modelData.id]?.name ?? row.modelData.name;
                        if (text !== Apps.label(row.modelData)) Apps.rename(row.modelData.id, text.trim() === std ? "" : text);
                        text = Qt.binding(() => Apps.label(row.modelData));
                    }
                }
                Txt { id: orig; x: 50; y: 23; visible: Apps.label(row.modelData) !== row.modelData.name; text: row.modelData.name; font.pixelSize: Theme.textSm; color: Theme.text2 }
                Hover {
                    anchors.right: parent.right; anchors.rightMargin: 62; anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: 14
                    Sym { anchors.centerIn: parent; text: row.off ? "visibility_off" : "visibility"; size: 18; color: row.off ? Theme.text3 : Theme.text2 }
                    onClicked: { const y = row.ListView.view.contentY, v = row.ListView.view; Apps.hide(row.modelData.id, !row.off); v.contentY = y; }
                }
                Toggle {
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    checked: Prefs.dockPinned.includes(row.modelData.id)
                    onToggled: v => v ? Prefs.pin(row.modelData.id) : Prefs.unpin(row.modelData.id)
                }
            }
        }
    }
}
