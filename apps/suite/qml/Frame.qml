import QtQuick
import Kit
// Every suite window: one sheet of glass, traffic lights, one menu, one dialog, one file picker.
AppWindow {
    id: w
    property real side: 0
    property real barH: 48
    property bool plain: false              // no content panel (calculator)
    property alias menu: menu
    property alias ask: ask
    property alias picker: picker
    property alias dim: panel.color
    property bool lights: true
    default property alias body: body.data
    visible: true
    Glass { anchors.fill: parent; side: w.side }
    Rectangle { id: panel; visible: !w.plain; x: w.side; width: parent.width - x; height: parent.height; color: "transparent" }     // only Player paints it (black behind video)
    Bar { win: w; width: parent.width; height: w.barH; visible: w.lights }
    Item { id: body; anchors.fill: parent }
    Lights { visible: w.lights; win: w; x: 18; y: Math.round((w.barH - 12) / 2) }
    Menu { id: menu }
    FilePicker { id: picker; asker: ask }
    Ask { id: ask }
}
