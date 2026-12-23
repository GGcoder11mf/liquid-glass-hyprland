pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User preferences, persisted to ~/.local/state/macos/prefs.json (written 400 ms after any change).
// Everything System Settings / Control Center can change lives here; HyprSync pushes the
// compositor-side ones into Hyprland live.
Singleton {
    id: root
    // MACOS_STATE: a separate state folder (used by test sessions)
    readonly property string stateDir: Quickshell.env("MACOS_STATE") || Quickshell.env("HOME") + "/.local/state/macos"

    // ── Appearance ──
    property bool dark: true
    property bool autoDark: false            // dark from 19:00 to 07:00
    property string accent: "blue"          // blue purple pink red orange yellow green graphite
    property real glassTint: 0               // 0 clear … 1 tinted; glassStyle is the nearer of the two
    property bool _gs: false
    onGlassTintChanged: { const s = glassTint >= 0.5 ? "tinted" : "clear"; if (glassStyle !== s) { _gs = true; glassStyle = s; _gs = false; } }
    onGlassStyleChanged: if (!_gs) glassTint = glassStyle === "tinted" ? 1 : 0
    property string iconStyle: "default"     // default | dark | clear | tinted: app icons in the Dock and Launchpad
    property string iconTint: "accent"
    property var ccItems: []                 // Control Centre: "id:WxH" in reading order, empty = the usual set (Controls.qml)
    // not shown in Launchpad and lists, still found by typing their name (System Settings › Apps)
    property var hiddenApps: ["xfce4-about", "Alacritty", "org.kde.konsole", "kitty", "footclient", "foot-server", "org.kde.ark", "wine-browsedrive", "wine-notepad", "wine-winecfg", "wine-uninstaller", "winetricks", "protontricks", "btop", "htop", "nvim", "vim", "micro", "btrfs-assistant", "snapper-tools", "garuda-network-assistant", "garuda-system-maintenance-settings", "garuda-toolbox", "setup-assistant", "octopi-cachecleaner", "octopi-notifier", "octopi-repoeditor", "thunar", "thunar-bulk-rename", "thunar-settings", "org.kde.dolphin", "cairo-dock", "cairo-dock-cairo", "cmake-gui", "assistant", "qdbusviewer", "linguist", "designer", "qv4l2", "qvidcap", "lstopo", "xgps", "xgpsspeed", "yad-icon-browser", "yad-settings", "libinput-gestures-qt", "org.kde.kmenuedit", "org.kde.plasma.emojier", "org.kde.kinfocenter", "kdesystemsettings", "systemsettings", "org.kde.plasma-systemmonitor", "org.kde.kwrite", "org.kde.kate", "org.kde.kcalc", "org.kde.okular", "org.kde.spectacle", "kvantummanager", "rofi", "rofi-theme-selector", "modem-manager-gui", "stoken-gui", "stoken-gui-small", "remote-viewer", "org.kde.krdc", "org.kde.krfb", "org.kde.kget", "reboot-to-uefi", "suspend-then-hibernate", "KeyboardVisualizer", "org.pipewire.Helvum", "com.saivert.pwvucontrol", "wihotspot", "org.kde.kdeconnect.nonplasma", "steamtinkerlaunch", "org.kde.discover", "org.garudalinux.firedragon", "org.gnome.Meld", "mpv", "displaycal", "displaycal-3dlut-maker", "displaycal-curve-viewer", "displaycal-profile-info", "displaycal-apply-profiles", "displaycal-scripting-client", "displaycal-synthprofile", "displaycal-testchart-editor", "displaycal-vrml-to-x3d-converter", "org.kde.bomber", "org.kde.bovo", "org.kde.granatier", "org.kde.kajongg", "org.kde.kapman", "org.kde.katomic", "org.kde.kblackbox", "org.kde.kblocks", "org.kde.kbounce", "org.kde.kbreakout", "org.kde.kdiamond", "org.kde.kdominate", "org.kde.kfourinline", "org.kde.kgoldrunner", "org.kde.kigo", "org.kde.killbots", "org.kde.kiriki", "org.kde.kjumpingcube", "org.kde.klickety", "org.kde.kmahjongg", "org.kde.knetwalk", "org.kde.kolf", "org.kde.kollision", "org.kde.klines", "org.kde.konquest", "org.kde.kreversi", "org.kde.ksirk", "org.kde.ksirkskineditor", "org.kde.ksnakeduel", "org.kde.kspaceduel", "org.kde.ksquares", "org.kde.ktuberling", "org.kde.kubrick", "org.kde.lskat", "org.kde.knavalbattle", "org.kde.palapeli", "org.kde.picmi", "org.kde.ksame", "org.kde.kshisen", "org.kde.skladnik", "wine-Programs-PathoSense Basic-Read Me", "wine-Programs-PathoSense Basic-Uninstall PathoSense Basic"]
    property var barOrder: []                // menu bar items, left to right (missing ones keep their usual place)
    property bool menuIcons: true
    property bool barFocus: false
    property bool barShortcuts: true
    property bool barAwake: false
    property bool barDark: false
    property bool barNight: false
    property bool barCapture: false
    property bool barLoad: false
    property string glassStyle: "clear"     // clear = see-through refracting glass · tinted = more opaque
    property real glassClarity: 1.0          // 0 frosted … 1 crystal clear (core of the lens)
    property real glassRefraction: 46        // glass thickness, px: how far the rim bends light
    property real glassBulb: 34              // max width of the curved edge, px
    property real glassAberration: 0.06      // chromatic fringe (bezel only)
    property real glassPanelClarity: 0.25     // clarity of text-heavy panels (menus, popovers, results)
    property real glassWindowClarity: 1.0    // clarity of translucent windows (terminals, Settings)
    property int glassBlur: 3                // frost strength (Liquid Glass frosts lightly; legibility comes from adaptivity)
    property bool reduceTransparency: false
    property bool reduceMotion: false

    // ── Windows ──
    property bool tiling: false
    property bool stageManager: false        // one app at a time, the others wait at the left edge (Stage.qml)
    property int rounding: 16
    property bool borders: true
    property bool shadows: true
    property real inactiveOpacity: 1.0
    property bool dimInactive: false
    property int gapsIn: 5
    property int gapsOut: 10
    property bool animations: true
    property real animSpeed: 1.0             // 0.5 slow … 2 fast
    property bool focusFollowsMouse: false
    property bool keepSizes: true               // windows open at the size they were closed with (plugins/liquidglass/sizes.hpp)
    property bool focusAlone: true              // …but a window that overlaps no other gets the focus when the pointer rests on it
    property bool snap: true
    property bool snapAssist: true           // … then offers the other windows for the other half
    property bool shelf: true                // shake a drag, or hold it at the top of the screen: the shelf
    property bool edgeTiling: true           // drag a window to an edge to fill that half or quarter
    property bool titlebars: true
    property int titlebarHeight: 32
    property bool titlebarIconsOnHover: true
    property bool glassButtons: true            // close, minimise and zoom as coloured glass (macOS 27)
    property bool clockOnDesktop: true          // the clock can be dragged and edited right on the desktop
    property bool titlebarCenter: true

    // ── Desktop & Dock ──
    property int dockSize: 52
    property bool dockMagnify: true
    property int dockMagnifySize: 82
    property bool dockLiquid: true           // the glass itself swells around the magnified icons
    property bool dockAutohide: false
    property string minimizeEffect: "genie"  // genie, off
    property bool dockShowRecents: true
    property var dockStacks: ["~/Downloads"] // folders beside the Trash (Stacks.qml)
    property bool dockIndicators: true
    property bool dockBounce: true
    property var dockPinned: ["rice.cove", "org.kde.dolphin", "launchpad", "rice.ripple", "zen", "foot", "code-oss", "spotify", "discord", "com.obsproject.Studio", "steam", "settings"]
    property string hotTL: "none"            // none mission launchpad notifs control desktop lock sleep spotlight
    property string hotTR: "none"
    property string hotBL: "none"
    property string hotBR: "none"

    // ── Menu bar ──
    property bool menuBarBackground: false
    property bool clock24h: false
    property bool clockSeconds: false
    property bool clockDate: true
    property bool clockWeekday: true
    property bool barMedia: true
    property bool barSound: true
    property bool barBluetooth: true
    property bool barNetwork: true
    property bool barSpotlight: true
    property bool barTray: true
    property bool barWeather: false

    // ── Notifications ──
    property bool dnd: false                 // before services/Focus.qml
    property string focus: ""                // the Focus that is on
    property real focusUntil: 0
    property string focusBy: "me"            // me | time | full
    property string focusLast: "dnd"
    property string focusSkip: ""
    property var focusBack: []               // what to switch back afterwards
    property var notifApps: []               // who has sent notifications
    property bool updateCheck: true
    property var focusModes: [{"id": "dnd", "name": "Do Not Disturb", "icon": "dark_mode", "color": "#5e5ce6", "allow": [], "on": false, "days": [1, 2, 3, 4, 5], "full": false, "dark": false, "warm": false, "from": 540, "to": 1020},
        {"id": "personal", "name": "Personal", "icon": "person", "color": "#bf5af2", "allow": [], "on": false, "days": [1, 2, 3, 4, 5], "full": false, "dark": false, "warm": false, "from": 1080, "to": 1320},
        {"id": "work", "name": "Work", "icon": "work", "color": "#0a84ff", "allow": [], "on": false, "days": [1, 2, 3, 4, 5], "full": false, "dark": false, "warm": false, "from": 540, "to": 1020},
        {"id": "sleep", "name": "Sleep", "icon": "bed", "color": "#30b0c7", "allow": [], "on": false, "days": [1, 2, 3, 4, 5, 6, 7], "full": false, "dark": false, "warm": true, "from": 1380, "to": 420},
        {"id": "play", "name": "Gaming", "icon": "sports_esports", "color": "#30d158", "allow": [], "on": false, "days": [1, 2, 3, 4, 5], "full": false, "dark": false, "warm": false, "from": 540, "to": 1020}]
    property int bannerSeconds: 5
    property bool notifPreviews: true

    // ── Displays ──
    property bool nightShift: false
    property bool nightShiftAuto: false      // 19:00 – 07:00
    property real nightShiftWarmth: 0.5

    // ── Keyboard / pointer ──
    property string kbLayout: "us"
    property string kbVariant: ""
    property int repeatRate: 35
    property int repeatDelay: 250
    property bool numlock: false
    property real mouseSensitivity: 0
    property bool mouseAccel: true
    property bool mouseNatural: false
    property bool tpNatural: true
    property bool tapToClick: true
    property real tpScroll: 0.3
    property real mouseScroll: 1.0

    // ── Lock Screen ──
    property int lockAfter: 5                // minutes idle, 0 = never
    property int screenOffAfter: 10
    property int sleepAfter: 0
    property bool lockOnSleep: true

    // ── Spotlight ──
    property bool spotFiles: true
    property bool spotCalc: true
    property bool spotSystem: true
    property bool spotWeb: true
    property string searchEngine: "duckduckgo"

    // ── Wallpaper ──
    property string wallpaper: ""           // "" = Glass Hills (drawn live) · picture · video · .heic / folder (dynamic)
    property string wallpaperDark: ""       // optional second picture used in dark mode
    property string hillsMode: "time"       // Glass Hills follows: time | appearance
    property int wallRotate: 0               // minutes between pictures, 0 = off
    property bool wallTimeTint: false        // warm / dim still pictures with the time of day
    property string wallFit: "fill"          // fill fit center stretch

    // ── Clock on the wallpaper (desktop + lock screen) ──
    property bool desktopClock: true
    property bool deskIcons: true            // files of ~/Desktop on the wallpaper
    property bool deskStacks: false          // … in piles by kind
    property bool depthEffect: true          // the subject of the picture stands in front of the clock
    property string clockStyle: "glass"      // glass solid tinted
    property var wallDepth: ({})               // picture → { mode, cut } chosen in Settings › Wallpaper
    property string clockFace: "classic"     // services/Clocks.qml lists them
    property string clockColor: "auto"       // auto white black, or an accent colour (Solid and Tinted)
    property real clockWide: 1.0             // width of the digits
    property bool clockShowSecs: false       // seconds on the wallpaper clock (the menu bar has its own)
    property bool clockShowDate: true
    property string clockPos: "auto"         // auto, or tl t tr l c r bl b br
    property real clockDX: 0.5               // clockPos "free": the clock's centre, fractions of the screen
    property real clockDY: 0.3
    property string clockFont: "Inter Display"
    property int clockWeight: 650
    property real clockSize: 1.0
    property real clockStretch: 1.0
    property string lockEngine: "shell"      // shell = this lock screen · hyprlock
    property string lockNotifs: "count"      // count apps off
    property bool lockMedia: true

    // ── Widgets: `widgetOrder` lists ids, `widgetData[id]` = { type, size, x, y, cfg } ──
    property bool widgets: true
    property var widgetOrder: ["w1", "w2", "w3", "w4"]
    property var widgetData: ({
        w1: { type: "weather", size: "m", x: 24, y: 54 },
        w2: { type: "calendar", size: "s", x: 24, y: 234 },
        w3: { type: "system", size: "s", x: 204, y: 234 },
        w4: { type: "music", size: "m", x: 24, y: 414 }
    })

    // ── Apps ──
    property bool iosNames: true             // Files, Safari, Photos … instead of Thunar, Zen, Gwenview
    property var appNames: ({})              // your own names: { desktopId: "Name" }

    // ── Dynamic Island ──
    property bool island: true
    property bool islandMedia: true
    // capture toolbar (⇧⌘5)
    property string capMode: "shot-area"        // shot|rec - screen|window|area
    property var capArea: []                    // last selection: x, y, w, h (screen px)
    property string capFolder: ""               // "" = Pictures/Screenshots
    property int capTimer: 0
    property string capMic: "none"
    property bool capSystemAudio: true
    property bool capClicks: false
    property bool capPointer: true
    property bool capThumb: true
    property int capFps: 60
    property bool islandEvents: true         // Bluetooth, volume, screenshots, Focus …

    // ── Misc ──
    property string tmDisk: ""                // Time Machine: the disk (UUID), its name for messages, folders left out
    property string tmName: ""
    property bool tmAuto: true
    property var tmSkip: []
    property real tmNagged: 0
    property bool screenTime: true
    property var stLimits: []                 // { key: app id or "cat:Games", min: minutes a day }
    property var stDown: ({ on: false, days: [1, 2, 3, 4, 5, 6, 7], from: 1380, to: 420, allow: [] })
    property bool keyPanel: false             // the on-screen keyboard; where (0 … 1 of the free way, -1: usual place) and how big (a key)
    property real keyPanelX: -1
    property real keyPanelY: -1
    property real keyPanelSize: 52
    property var emojiRecent: ["😀", "❤️", "👍", "🎉", "🔥", "😂", "✨", "🙏", "👀"]
    property string emojiTone: ""
    // Accessibility
    property bool contrast: false
    property int pointerSize: 24
    property string colorFilter: ""          // gray protan deutan tritan
    property real colorFilterAmount: 1
    property bool invertColors: false
    property bool stickyKeys: false
    property bool zoomKeys: true
    property real voiceRate: 1
    property string saver: "drops"           // services/Saver.qml
    property int saverAfter: 5
    property bool saverClock: true
    property int weekStart: 1                // 0 Sunday, 1 Monday, 6 Saturday
    property bool fahrenheit: false
    property var loginItems: []              // services/LoginItems.qml
    property bool ambience: false            // background sounds (services/Ambience.qml)
    property string ambienceSound: "rain"
    property real ambienceVolume: 0.5
    property bool ambiencePause: true
    property bool replaceText: true
    property var replacements: [{ from: "omw", to: "On my way!" }]      // Typer.qml
    property bool spotClip: true             // Spotlight: clipboard history
    property bool spotMenus: true            // … and the commands in the menus of the app in front
    property bool caffeine: false
    property var launches: ({})

    readonly property var _keys: ["dark", "autoDark", "accent", "glassStyle", "glassTint", "iconStyle", "iconTint", "barOrder", "ccItems", "hiddenApps", "barFocus", "barShortcuts", "menuIcons", "barAwake", "barDark", "barNight", "barCapture", "barLoad", "glassClarity", "glassRefraction", "glassBulb",
        "glassAberration", "glassPanelClarity", "glassWindowClarity", "glassBlur", "reduceTransparency", "reduceMotion", "tiling", "stageManager", "rounding", "borders", "shadows",
        "inactiveOpacity", "dimInactive", "gapsIn", "gapsOut", "animations", "animSpeed", "focusFollowsMouse", "focusAlone", "keepSizes", "glassButtons", "clockOnDesktop", "snap", "edgeTiling", "snapAssist", "shelf",
        "titlebars", "titlebarHeight", "titlebarIconsOnHover", "titlebarCenter", "dockSize", "dockMagnify", "dockMagnifySize",
        "dockLiquid", "dockAutohide", "minimizeEffect", "dockShowRecents", "dockStacks", "dockIndicators", "dockBounce", "dockPinned", "hotTL", "hotTR", "hotBL", "hotBR",
        "menuBarBackground", "clock24h", "clockSeconds", "clockDate", "clockWeekday", "barMedia", "barSound", "barBluetooth",
        "barNetwork", "barSpotlight", "barTray", "barWeather", "dnd", "bannerSeconds", "notifPreviews", "nightShift",
        "nightShiftAuto", "nightShiftWarmth", "kbLayout", "kbVariant", "repeatRate", "repeatDelay", "numlock",
        "mouseSensitivity", "mouseAccel", "mouseNatural", "tpNatural", "tapToClick", "tpScroll", "mouseScroll", "lockAfter",
        "screenOffAfter", "sleepAfter", "lockOnSleep", "spotFiles", "spotCalc", "spotSystem", "spotWeb", "spotClip", "spotMenus", "searchEngine",
        "wallpaper", "wallFit", "caffeine", "launches", "wallpaperDark", "hillsMode", "wallRotate", "wallTimeTint",
        "desktopClock", "deskIcons", "deskStacks", "depthEffect", "wallDepth", "clockStyle", "clockFace", "clockColor", "clockWide", "clockShowSecs", "clockShowDate", "clockPos", "clockDX", "clockDY", "clockFont", "clockWeight", "clockSize", "clockStretch", "lockEngine", "lockNotifs", "lockMedia",
        "tmDisk", "tmName", "tmAuto", "tmSkip", "tmNagged", "screenTime", "stLimits", "stDown", "keyPanel", "keyPanelX", "keyPanelY", "keyPanelSize",
        "widgets", "widgetOrder", "widgetData", "iosNames", "appNames", "island", "islandMedia", "islandEvents",
        "capMode", "capArea", "capFolder", "capTimer", "capMic", "capSystemAudio", "capClicks", "capPointer", "capThumb", "capFps", "emojiRecent", "emojiTone", "replaceText", "replacements",
        "contrast", "pointerSize", "colorFilter", "colorFilterAmount", "invertColors", "stickyKeys", "zoomKeys", "voiceRate",
        "ambience", "ambienceSound", "ambienceVolume", "ambiencePause", "loginItems", "weekStart", "fahrenheit", "saver", "saverAfter", "saverClock",
        "focus", "focusUntil", "focusBy", "focusLast", "focusSkip", "focusBack", "notifApps", "focusModes", "updateCheck"]
    property bool loaded: false
    readonly property var defaults: ({})

    function pin(id: string): void { if (!dockPinned.includes(id)) dockPinned = [...dockPinned, id]; }
    function unpin(id: string): void { dockPinned = dockPinned.filter(x => x !== id); }
    function movePinned(id: string, to: int): void {
        const a = dockPinned.filter(x => x !== id);
        a.splice(Math.max(0, Math.min(a.length, to)), 0, id);
        dockPinned = a;
    }
    function noteLaunch(id: string): void {
        const l = Object.assign({}, launches);
        l[id] = (l[id] ?? 0) + 1;
        launches = l;
    }
    function reset(keys: var): void {
        for (const k of keys) if (k in defaults) root[k] = defaults[k];
    }

    Component.onCompleted: {
        for (const k of _keys) {
            const v = root[k];
            defaults[k] = Array.isArray(v) ? [...v] : (typeof v === "object" ? Object.assign({}, v) : v);
            root[k + "Changed"].connect(() => { if (root.loaded) save.restart(); });
        }
    }

    // time-based appearance
    Timer {
        interval: 60000; running: root.autoDark || root.nightShiftAuto; repeat: true; triggeredOnStart: true
        onTriggered: {
            const h = new Date().getHours();
            const night = h >= 19 || h < 7;
            if (root.autoDark && root.dark !== night) root.dark = night;
            if (root.nightShiftAuto && root.nightShift !== night) root.nightShift = night;
        }
    }

    FileView {
        id: file
        path: root.stateDir + "/prefs.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text());
                // schema 3 (clear Liquid Glass): the old frosted-glass values are replaced by the new defaults once
                const reset = (j.schema ?? 0) < 3 ? ["glassBlur", "glassBulb", "glassRefraction", "glassAberration", "glassClarity", "glassPanelClarity", "glassWindowClarity"] : [];
                for (const k of root._keys) if (k in j && !reset.includes(k)) root[k] = j[k];
                if ((j.schema ?? 0) < 3) root.dockPinned = root.dockPinned.map(x => x === "thunar" ? "org.kde.dolphin" : x);
                if ((j.schema ?? 0) < 4) {                 // Cove and Ripple join the Dock once; unpin them like any other app
                    const d = root.dockPinned.slice();
                    if (!d.includes("rice.cove")) d.unshift("rice.cove");
                    if (!d.includes("rice.ripple")) d.splice(d.includes("launchpad") ? d.indexOf("launchpad") + 1 : 1, 0, "rice.ripple");
                    root.dockPinned = d;
                }
                if ((j.schema ?? 0) < 5) {                 // fewer clock faces; the clock's position is now its centre
                    if (!Clocks.faces.some(f => f.id === root.clockFace)) root.clockFace = "classic";
                    root.clockDX = 0.5; root.clockDY = 0.3;
                    const w = Object.assign({}, root.widgetData);
                    for (const k in w) if (w[k].type === "digital" && !Clocks.faces.some(f => f.id === w[k].cfg?.face)) w[k] = Object.assign({}, w[k], { cfg: Object.assign({}, w[k].cfg, { face: "classic" }) });
                    root.widgetData = w;
                }
                if ((j.schema ?? 0) < 5) save.restart();
            } catch (e) {}
            root.loaded = true;
        }
        onLoadFailed: root.loaded = true
    }
    Timer {
        id: save
        interval: 400
        onTriggered: {
            const o = {};
            for (const k of root._keys) o[k] = root[k];
            o.schema = 5;
            Quickshell.execDetached(["mkdir", "-p", root.stateDir]);
            file.setText(JSON.stringify(o, null, 2) + "\n");
        }
    }
}
