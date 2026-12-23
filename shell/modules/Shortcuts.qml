import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

// Hyprland global shortcuts: hl.dsp.global("macos:<name>")
Scope {
    component Sc: GlobalShortcut { appid: "macos" }

    Sc { name: "spotlight";    description: "Spotlight";             onPressed: Shell.toggleOverlay("spotlight") }
    Sc { name: "emoji";        description: "Emoji & Symbols";       onPressed: Shell.toggleOverlay("emoji") }
    Sc { name: "lookup";       description: "Look Up";               onPressed: Shell.toggleOverlay("lookup") }
    Sc { name: "keyboard";     description: "On-Screen Keyboard";     onPressed: Prefs.keyPanel = !Prefs.keyPanel }
    Sc { name: "speak";        description: "Read the selection aloud"; onPressed: Words.speakSelection() }
    Sc { name: "clipboard";    description: "Clipboard history";     onPressed: Shell.spotlight("clip") }
    Sc { name: "launchpad";    description: "Launchpad";             onPressed: Shell.toggleOverlay("launchpad") }
    Sc { name: "mission";      description: "Mission Control";       onPressed: Shell.toggleOverlay("mission") }
    Sc { name: "control";      description: "Control Center";        onPressed: Shell.togglePopup("control", -1) }
    Sc { name: "notifs";       description: "Notification Center";   onPressed: Shell.togglePopup("notifs", -1) }
    Sc { name: "settings";     description: "System Settings";       onPressed: Shell.openSettings("") }
    Sc { name: "shortcuts";    description: "Keyboard shortcuts";    onPressed: Shell.openSettings("keyboard") }
    Sc { name: "logout";       description: "Log out";               onPressed: Shell.confirm("logout") }
    Sc { name: "tiling";       description: "Tiling mode";           onPressed: Shell.setTiling(!Prefs.tiling) }
    Sc { name: "switcher";     description: "App switcher";          onPressed: Shell.switcherStep(1) }
    Sc { name: "switcherPrev"; description: "App switcher backwards"; onPressed: Shell.switcherStep(-1) }
    Sc { name: "switcherCommit"; description: "App switcher: switch";  onPressed: Shell.switcherAction("commit") }
    Sc { name: "switcherCancel"; description: "App switcher: cancel";  onPressed: Shell.switcherAction("cancel") }
    Sc { name: "switcherQuit";   description: "App switcher: quit app"; onPressed: Shell.switcherAction("quit") }
    Sc { name: "switcherHide";   description: "App switcher: hide app"; onPressed: Shell.switcherAction("hide") }
}
