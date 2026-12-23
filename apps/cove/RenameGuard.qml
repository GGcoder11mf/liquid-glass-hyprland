import QtQuick
// While a name is being edited, a press anywhere else in the window keeps the new name and then does what it always does.
MouseArea {
    required property var pane
    anchors.fill: parent; z: 800
    enabled: !!pane && pane.renaming !== ""; visible: enabled
    acceptedButtons: Qt.AllButtons
    onPressed: m => {
        const f = Window.activeFocusItem, p = f ? f.mapFromItem(this, m.x, m.y) : null;
        if (!p || p.x < -6 || p.y < -6 || p.x > f.width + 6 || p.y > f.height + 6) { if (f && f.commit) f.commit(); else pane.renaming = ""; }
        m.accepted = false;
    }
    onWheel: w => w.accepted = false
}
