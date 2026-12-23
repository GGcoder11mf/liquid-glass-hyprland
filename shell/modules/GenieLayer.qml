import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Minimising: the window is poured into the Dock, and back out of it. One click-through surface per flight, only while
// it flies. The real window is swapped for its picture, and back, while both are in exactly the same place.
Variants {
    model: Genie.flights
    PanelWindow {
        id: win
        required property var modelData
        readonly property var f: modelData
        screen: Quickshell.screens.find(s => f.x + f.w / 2 >= s.x && f.x + f.w / 2 < s.x + s.width && f.y + 10 >= s.y && f.y + 10 < s.y + s.height) ?? Shell.screen
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-genie"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region {}
        property bool shown: false
        ScreencopyView {
            id: shot
            width: win.f.w; height: win.f.h
            captureSource: win.f.win?.wayland ?? null
            live: false
            onHasContentChanged: if (hasContent) go.start()
        }
        ShaderEffectSource { id: tex; width: win.f.w; height: win.f.h; sourceItem: shot; hideSource: true; visible: false; smooth: true; mipmap: false }
        ShaderEffect {
            id: fx
            width: win.f.w; height: win.f.h
            visible: win.shown
            property var src: tex
            property real t: win.f.back ? 1 : 0
            property vector4d wrect: Qt.vector4d(win.f.x - win.sx, win.f.y - win.sy, win.f.w, win.f.h)
            readonly property real cx: (Genie.slots[win.f.addr] ?? Genie.trashX) - win.sx
            property vector4d srect: Qt.vector4d(cx - Prefs.dockSize * 0.42, Genie.dockY - win.sy, Prefs.dockSize * 0.84, 1)
            mesh: GridMesh { resolution: Qt.size(12, 64) }
            vertexShader: Qt.resolvedUrl("../shaders/genie.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../shaders/genie.frag.qsb")
        }
        readonly property real sx: screen?.x ?? 0
        readonly property real sy: screen?.y ?? 0
        // no picture (the window vanished, or can't be captured): do it plainly
        Timer { running: !win.shown; interval: 350; onTriggered: { win.f.back ? Windows.bring(win.f.win) : Genie.park(win.f.addr); Genie.done(win.f.addr); } }
        SequentialAnimation {
            id: go
            ScriptAction { script: win.shown = true }
            PauseAnimation { duration: 34 }                                  // the picture is on screen before the window goes
            ScriptAction { script: { Genie.anim(win.f.addr, false); if (!win.f.back) Genie.park(win.f.addr); } }
            NumberAnimation { target: fx; property: "t"; to: win.f.back ? 0 : 1; duration: win.f.back ? 400 : 460; easing.type: Easing.InOutSine }
            ScriptAction { script: if (win.f.back) Windows.bring(win.f.win) }
            PauseAnimation { duration: win.f.back ? 70 : 0 }                 // … and the window is back before the picture goes
            ScriptAction { script: { Genie.anim(win.f.addr, true); Genie.done(win.f.addr); } }
        }
    }
}
