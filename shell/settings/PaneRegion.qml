import QtQuick
import Quickshell
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    Component.onCompleted: { Machine.read(); Machine.lists(); }
    SystemClock { id: now; precision: SystemClock.Seconds }
    readonly property var loc: Qt.locale(Machine.region.replace(/[.@].*/, ""))
    readonly property string city: Machine.zone.split("/").pop().replace(/_/g, " ")
    Group {
        title: "Date & Time"
        footer: Machine.error
        SToggle { label: "Set the time by itself"; sub: Machine.ntp ? (Machine.synced ? "From time servers on the internet" : "Waiting for a time server…") : "Off: this computer's own clock"; icon: "schedule"; iconColor: Theme.accent; enabled: !Machine.busy; checked: Machine.ntp; onToggled: v => Machine.setNtp(v) }
        SRow {
            label: "Date and time"; sub: Qt.formatDate(now.date, "dddd d MMMM yyyy")
            Row {
                spacing: 8
                Txt { visible: Machine.ntp; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 }; color: Theme.text2; text: Qt.formatTime(now.date, Prefs.clock24h ? "HH:mm:ss" : "h:mm:ss AP") }
                SField { id: tf; visible: !Machine.ntp; width: 160; onVisibleChanged: if (visible) value = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm") }
                SButton { visible: !Machine.ntp; text: "Set"; enabled: /^\d{4}-\d\d-\d\d \d\d:\d\d(:\d\d)?$/.test(tf.input.text.trim()); onClicked: Machine.setTime(tf.input.text.trim().length === 16 ? tf.input.text.trim() + ":00" : tf.input.text.trim()) }
            }
        }
        SPick { label: "Time zone"; sub: Machine.zone.split("/")[0]; current: pane.city; value: Machine.zone; options: Machine.zones; onPicked: v => Machine.setZone(v) }
        SToggle { label: "24-hour time"; key: "clock24h" }
    }
    Group {
        title: "Language & Region"
        footer: Machine.restart ? "Saved. It is used from the next restart on." : "Apps follow these from the next restart on. This desktop itself is in English."
        SPick { label: "Language"; sub: "For apps that are translated"; icon: "language"; iconColor: Theme.accent; current: Machine.nameOf(Machine.lang) || Machine.lang; value: Machine.lang; options: Machine.locales; onPicked: v => Machine.setLanguage(v, Machine.region) }
        SPick { label: "Region"; sub: "Dates, numbers and money"; current: Machine.nameOf(Machine.region) || Machine.region; value: Machine.region; options: Machine.locales; onPicked: v => Machine.setLanguage(Machine.lang, v) }
        SInfo { label: "Example"; value: pane.loc.toString(now.date, Locale.ShortFormat).replace(/ GMT.*/, "") + "   " + Number(1234567.89).toLocaleString(pane.loc, "f", 2) }
        SInfo { label: "Money"; value: Number(4567.89).toLocaleCurrencyString(pane.loc) }
        SChoice { label: "First day of the week"; key: "weekStart"; options: [{ value: 1, label: "Monday" }, { value: 0, label: "Sunday" }, { value: 6, label: "Saturday" }] }
        SChoice { label: "Temperature"; key: "fahrenheit"; segmented: true; options: [{ value: false, label: "°C" }, { value: true, label: "°F" }] }
    }
}
