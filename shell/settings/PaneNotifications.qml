import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Focus"
        SToggle { label: "Do Not Disturb"; sub: "Silence banners; notifications still collect in Notification Centre"; icon: "dark_mode"; iconColor: "#5e5ce6"; key: "dnd" }
    }
    Group {
        title: "Notifications"
        SSlider { label: "Banner duration"; key: "bannerSeconds"; from: 2; to: 15; step: 1; fmt: v => Math.round(v) + " s" }
        SToggle { label: "Show previews"; sub: "Show the message text in banners and Notification Centre"; key: "notifPreviews" }
        SRow {
            label: "Notification Centre"
            sub: Notifs.count + " notification" + (Notifs.count === 1 ? "" : "s")
            SButton { text: "Clear All"; onClicked: Notifs.clear() }
        }
        SRow {
            label: "Send a test notification"
            SButton { text: "Test"; onClicked: Notifs.test("System Settings", "Notifications are working", "This is how a banner looks.") }
        }
    }
}
