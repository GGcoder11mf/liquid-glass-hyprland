import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Widgets"
        SToggle { label: "Show widgets on the desktop"; key: "widgets" }
        SChoice { label: "Style"; key: "widgetStyle"; segmented: true; options: [{ value: "clear", label: "Clear" }, { value: "tinted", label: "Tinted" }] }
        SRow { label: "Add, move or remove"; sub: "Or right-click the desktop"; SButton { text: "Edit Widgets…"; primary: true; onClicked: { Shell.settingsOpen = false; Prefs.widgets = true; Shell.widgetEdit = true; } } }
        SRow { label: "Reset widgets"; SButton { text: "Defaults"; onClicked: { Prefs.widgetOrder = []; Prefs.reset(["widgetData", "widgetOrder"]); } } }
    }
    Group {
        title: "Dynamic Island"
        footer: "Appears in the middle of the menu bar when something is happening. Type “timer 5m tea” in Spotlight to start a timer."
        SToggle { label: "Dynamic Island"; key: "island" }
        SToggle { label: "Now playing"; sub: "Rest the pointer on it to open the player"; icon: "music_note"; iconColor: Theme.red; enabled: Prefs.island; key: "islandMedia" }
        SToggle { label: "Events"; sub: "Volume, Bluetooth devices, Focus, microphone"; icon: "bolt"; iconColor: Theme.orange; enabled: Prefs.island; key: "islandEvents" }
    }
}
