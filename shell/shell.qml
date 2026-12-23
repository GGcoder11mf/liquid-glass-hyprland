//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma IconTheme WhiteSur-dark
// macOS (Tahoe-style) shell for the "macos" Hyprland rice.
import QtQuick
import Quickshell
import "modules"
import "desk"
import qs.services

ShellRoot {
    settings.watchFiles: false
    readonly property string _sync: HyprSync.rice     // instantiate the Hyprland sync singleton
    readonly property bool _reminders: Reminders.loaded
    readonly property bool _focus: Focus.on
    readonly property bool _time: ScreenTime.loaded
    readonly property bool _backup: Backup.set
    readonly property bool _chains: Chains.loaded
    readonly property bool _login: LoginItems.ready
    readonly property int _updates: Updates.count
    readonly property bool _ambience: Ambience.wanted
    Shortcuts {}
    Background {}
    Widgets {}
    ClockEdit {}
    MenuBar {}
    Dock {}
    GenieLayer {}
    StageStrip {}
    StackView {}
    Popups {}
    StatusMenus {}
    ControlCenter {}
    NotificationCenter {}
    Banners {}
    Hud {}
    Spotlight {}
    EmojiPicker {}
    LookUp {}
    StickyKeys {}
    Launchpad {}
    MissionControl {}
    Switcher {}
    Dialogs {}
    HotCorners {}
    Island {}
    LockScreen {}
    Snap {}
    SplitBar {}
    Capture {}
    SaverWindow {}
    ShelfPanel {}
    KeyPanel {}
    TimeUp {}
    Settings {}
}
