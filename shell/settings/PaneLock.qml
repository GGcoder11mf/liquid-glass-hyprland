import QtQuick
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    readonly property var mins: [{ value: 0, label: "Never" }, { value: 1, label: "After 1 minute" }, { value: 2, label: "After 2 minutes" },
        { value: 5, label: "After 5 minutes" }, { value: 10, label: "After 10 minutes" }, { value: 15, label: "After 15 minutes" },
        { value: 20, label: "After 20 minutes" }, { value: 30, label: "After 30 minutes" }, { value: 60, label: "After 1 hour" }]
    Group {
        title: "Lock Screen"
        footer: "Timers count while you aren't using the keyboard or pointer. Apps playing video can keep the screen awake."
        SChoice { id: c1; label: "Lock the screen when inactive"; key: "lockAfter"; options: pane.mins }
        SChoice { label: "Turn display off when inactive"; key: "screenOffAfter"; options: c1.options }
        SChoice { label: "Put the computer to sleep when inactive"; key: "sleepAfter"; options: c1.options }
        SToggle { label: "Lock when the computer goes to sleep"; key: "lockOnSleep" }
    }
    Group {
        title: "Look"
        footer: "The lock screen uses the desktop's wallpaper and clock (Settings › Wallpaper), so locking never changes the picture. hyprlock is used as a fallback in any case."
        SChoice { label: "Lock screen"; key: "lockEngine"; options: [{ value: "shell", label: "Seamless" }, { value: "hyprlock", label: "hyprlock" }] }
        SChoice { label: "Notifications"; sub: "Their content is never shown"; key: "lockNotifs"; options: [{ value: "count", label: "Show count" }, { value: "apps", label: "Show count and apps" }, { value: "off", label: "Off" }] }
        SToggle { label: "Show what's playing"; key: "lockMedia" }
    }
    Group {
        SRow { label: "Lock now"; sub: "⌃⌘Q"; SButton { text: "Lock Screen"; onClicked: Shell.run("loginctl lock-session") } }
        SToggle { label: "Keep awake"; sub: "Prevent idle lock, display sleep and sleep"; icon: "coffee"; iconColor: Theme.orange; key: "caffeine" }
    }
}
