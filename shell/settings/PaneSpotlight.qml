import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Search Results"
        footer: "Applications are always shown. ⌘Space opens Spotlight."
        SToggle { label: "Calculator & conversions"; sub: "= 2^10, 20 usd in eur, 5 km to miles"; icon: "calculate"; iconColor: "#8e8e93"; key: "spotCalc" }
        SToggle { label: "System actions"; sub: "Lock, Restart, Dark Mode, Night Shift…"; icon: "settings"; iconColor: "#8e8e93"; key: "spotSystem" }
        SToggle { label: "Files & folders"; sub: "Names in your home folder"; icon: "description"; iconColor: "#0a84ff"; key: "spotFiles" }
        SToggle { label: "Menu commands"; sub: "Everything in the menus of the app in front"; icon: "menu_open"; iconColor: "#ff9f0a"; key: "spotMenus" }
        SToggle { label: "Clipboard history"; sub: "⌘V: what you copied, ready to paste again. Off also hides it here"; icon: "content_paste"; iconColor: "#bf5af2"; key: "spotClip" }
        SToggle { label: "Web search"; icon: "travel_explore"; iconColor: "#0a84ff"; key: "spotWeb" }
        SChoice {
            label: "Search engine"; key: "searchEngine"
            options: [{ value: "duckduckgo", label: "DuckDuckGo" }, { value: "google", label: "Google" }, { value: "bing", label: "Bing" },
                      { value: "brave", label: "Brave Search" }, { value: "startpage", label: "Startpage" }]
        }
    }
}
