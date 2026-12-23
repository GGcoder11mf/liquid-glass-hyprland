import QtQuick
import qs.services
import qs.widgets

// Desktop & Dock: the Dock, windows (shape, behaviour, titlebars), animation and Hot Corners.
Column {
    id: pane
    spacing: 22
    readonly property var cornerOpts: [
        { value: "none", label: "—" }, { value: "mission", label: "Mission Control" }, { value: "launchpad", label: "Launchpad" },
        { value: "spotlight", label: "Spotlight" }, { value: "notifs", label: "Notification Centre" }, { value: "control", label: "Control Centre" },
        { value: "desktop", label: "Desktop" }, { value: "note", label: "Quick Note" }, { value: "clip", label: "Clipboard History" }, { value: "saver", label: "Screen Saver" }, { value: "lock", label: "Lock Screen" }, { value: "sleep", label: "Put Display to Sleep" }]

    Group {
        title: "Dock"
        SSlider { label: "Size"; key: "dockSize"; from: 32; to: 96; step: 1; fmt: v => Math.round(v) + " px" }
        SToggle { label: "Magnification"; key: "dockMagnify" }
        SSlider { label: "Magnified size"; enabled: Prefs.dockMagnify; key: "dockMagnifySize"; from: Prefs.dockSize; to: 128; step: 1; fmt: v => Math.round(v) + " px" }
        SToggle { label: "Liquid glass swell"; sub: "The Dock's glass rises around the icons under the pointer"; key: "dockLiquid"; enabled: Prefs.dockMagnify }
        SToggle { label: "Automatically hide and show the Dock"; key: "dockAutohide" }
        SToggle { label: "Genie effect"; sub: "Minimised windows pour into the Dock"; checked: Prefs.minimizeEffect === "genie"; onToggled: Prefs.minimizeEffect = checked ? "off" : "genie" }
        SToggle { label: "Animate opening applications"; key: "dockBounce" }
        SToggle { label: "Show indicators for open applications"; key: "dockIndicators" }
        SToggle { label: "Show suggested and recent apps in Dock"; key: "dockShowRecents" }
    }

    Group {
        title: "Windows"
        SToggle { label: "Stage Manager"; sub: "One app in the middle, the others wait at the left edge. Shift-click one to put it beside"; key: "stageManager"; enabled: !Prefs.tiling }
        SToggle { label: "Tiling"; sub: "Arrange windows side by side automatically instead of floating them"; key: "tiling" }
        SToggle { label: "Title bars"; sub: "Traffic-light title bars on apps without their own"; key: "titlebars" }
        SSlider { label: "Title bar height"; enabled: Prefs.titlebars; key: "titlebarHeight"; from: 24; to: 44; step: 1; fmt: v => Math.round(v) + " px" }
        SToggle { label: "Glass window buttons"; sub: "Close, minimise and zoom as coloured glass that springs when pressed"; key: "glassButtons" }
        SToggle { label: "Show symbols on hover"; enabled: Prefs.titlebars; sub: "× − + appear only when the pointer is over the buttons"; key: "titlebarIconsOnHover" }
        SToggle { label: "Centre window titles"; enabled: Prefs.titlebars; key: "titlebarCenter" }
        SSlider { label: "Corner radius"; key: "rounding"; from: 0; to: 30; step: 1; fmt: v => Math.round(v) + " px" }
        SSlider { label: "Gaps between tiled windows"; key: "gapsIn"; from: 0; to: 24; step: 1; fmt: v => Math.round(v) + " px" }
        SSlider { label: "Gaps at screen edges"; key: "gapsOut"; from: 0; to: 40; step: 1; fmt: v => Math.round(v) + " px" }
        SToggle { label: "Window shadows"; key: "shadows" }
        SToggle { label: "Window outline"; sub: "A hairline around every window"; key: "borders" }
        SSlider { label: "Inactive window opacity"; key: "inactiveOpacity"; from: 0.5; to: 1; step: 0.01; fmt: v => Math.round(v * 100) + "%" }
        SToggle { label: "Dim inactive windows"; key: "dimInactive" }
        SToggle { label: "Focus follows mouse"; sub: "Off: click a window to focus it, like macOS"; key: "focusFollowsMouse" }
        SToggle { label: "Reopen windows at their last size"; sub: "Every app opens as wide and as high as you closed it, also after a restart"; key: "keepSizes" }
        SToggle { label: "Focus windows that stand alone"; sub: "When no windows overlap, resting the pointer on one is enough; no click needed"; enabled: !Prefs.focusFollowsMouse; key: "focusAlone" }
        SToggle { label: "Drag windows to screen edges to tile"; sub: "Sides, corners and the top: the glass shows where the window will go"; key: "edgeTiling"; enabled: !Prefs.tiling }
        SToggle { label: "Offer windows for the other half"; sub: "After a window takes one side, pick one for the other"; key: "snapAssist"; enabled: Prefs.edgeTiling && !Prefs.tiling }
        SToggle { label: "Shelf"; sub: "Shake something you are dragging, or hold it at the top of the screen, to put it down for a moment"; key: "shelf" }
        SToggle { label: "Snap windows to edges and each other"; key: "snap" }
    }

    Group {
        title: "Animation"
        SToggle { label: "Animations"; key: "animations" }
        SSlider { label: "Speed"; enabled: Prefs.animations; key: "animSpeed"; from: 0.5; to: 2; step: 0.1; ticks: 4; fmt: v => v.toFixed(1) + "×" }
    }

    Group {
        title: "Hot Corners"
        footer: "Move the pointer into a corner of the screen and pause to run its action."
        SChoice { label: "Top left"; key: "hotTL"; options: pane.cornerOpts }
        SChoice { label: "Top right"; key: "hotTR"; options: pane.cornerOpts }
        SChoice { label: "Bottom left"; key: "hotBL"; options: pane.cornerOpts }
        SChoice { label: "Bottom right"; key: "hotBR"; options: pane.cornerOpts }
    }
}
