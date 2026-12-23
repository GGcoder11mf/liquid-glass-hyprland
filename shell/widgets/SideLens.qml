import QtQuick
import qs.services

// The selection of a sidebar as a piece of glass (shaders/sidelens.frag). Use it as the list's layer.effect:
//   layer.enabled: true
//   layer.effect: SideLens { goal: Qt.rect(row under selection, in the list); tint: … }
ShaderEffect {
    id: s
    property var source
    property rect goal                       // height 0: nothing is selected
    property real scroll: 0                  // follows at once, without gliding
    property color tint
    property real corner: 8
    property real edge: Theme.dark ? 0.30 : 0.10
    property real held: 0
    property real y1: 0                      // the edge that leads is quicker: the drop stretches, then gathers itself
    property real y2: 0
    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector4d pill: Qt.vector4d(goal.x, y1 - scroll, goal.width, y2 - y1)
    fragmentShader: Qt.resolvedUrl("../shaders/sidelens.frag.qsb")
    property bool ready: false
    function go(): void {
        const a = goal.y, b = goal.y + goal.height;
        if (a === y1 && b === y2 && !run.running) return;
        run.stop();
        if (!ready || goal.height <= 0 || y2 - y1 < 1 || Prefs.reduceMotion) { y1 = a; y2 = b; held = 0; ready = goal.height > 0; return; }
        const down = a > y1;
        a1.to = a; a2.to = b; a1.duration = down ? 320 : 240; a2.duration = down ? 240 : 320;
        run.start();
    }
    onGoalChanged: Qt.callLater(go)
    Component.onCompleted: go()
    SequentialAnimation {
        id: run
        ParallelAnimation {
            NumberAnimation { target: s; property: "held"; to: 1; duration: 90; easing.type: Easing.OutCubic }
            NumberAnimation { id: a1; target: s; property: "y1"; easing.type: Easing.InOutCubic }
            NumberAnimation { id: a2; target: s; property: "y2"; easing.type: Easing.InOutCubic }
        }
        NumberAnimation { target: s; property: "held"; to: 0; duration: 220; easing.type: Easing.InOutCubic }
    }
}
