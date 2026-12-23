import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Menu Bar"
        SToggle { label: "Show menu bar background"; sub: "Off: the menu bar floats on the wallpaper, like Tahoe"; key: "menuBarBackground" }
    }
    Group {
        title: "Clock"
        SToggle { label: "Show date"; key: "clockDate" }
        SToggle { label: "Show day of the week"; key: "clockWeekday" }
        SToggle { label: "Use 24-hour clock"; key: "clock24h" }
        SToggle { label: "Display the time with seconds"; key: "clockSeconds" }
    }
    Group {
        title: "Menu Bar Items"
        footer: "Control Centre and the clock are always shown."
        SToggle { label: "Now Playing"; icon: "music_note"; iconColor: Theme.red; key: "barMedia" }
        SToggle { label: "Sound"; icon: "volume_up"; iconColor: Theme.red; key: "barSound" }
        SToggle { label: "Bluetooth"; icon: "bluetooth"; iconColor: "#0a84ff"; key: "barBluetooth" }
        SToggle { label: "Network"; icon: "lan"; iconColor: "#0a84ff"; key: "barNetwork" }
        SToggle { label: "Weather"; icon: "partly_cloudy_day"; iconColor: "#32ade6"; key: "barWeather" }
        SToggle { label: "Spotlight"; icon: "search"; iconColor: "#8e8e93"; key: "barSpotlight" }
        SToggle { label: "App indicators (tray)"; icon: "apps"; iconColor: "#8e8e93"; key: "barTray" }
    }
}
