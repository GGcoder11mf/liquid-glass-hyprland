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
        title: "Menus"
        SToggle { label: "Icons in menus"; sub: "Off: menus show only words, like macOS 27"; key: "menuIcons" }
    }
    Group {
        title: "Menu Bar Items"
        footer: "Drag a row to change the order; the top one stands furthest left. Control Centre and the clock are always shown."
        Item {
            id: list
            readonly property int rowH: 42
            property string held: ""
            property real heldY: 0
            property var shown: BarItems.order
            width: parent.width; height: shown.length * rowH
            Repeater {
                model: Object.keys(BarItems.defs)
                Item {
                    id: row
                    required property string modelData
                    readonly property var def: BarItems.defs[modelData]
                    readonly property bool up: list.held === modelData
                    width: list.width; height: list.rowH
                    z: up ? 2 : 0
                    y: up ? list.heldY : list.shown.indexOf(modelData) * list.rowH
                    Behavior on y { enabled: !row.up; NumberAnimation { duration: Prefs.reduceMotion ? 0 : 240; easing.type: Easing.OutCubic } }
                    Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 9; color: Theme.dark ? "#4a4a50" : "#ffffff"; opacity: row.up ? 0.92 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                    Rectangle { visible: !row.up && row.y > 1; x: 12; width: parent.width - 24; height: 1; color: Theme.separator }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: row.up ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        preventStealing: true
                        property real from: 0
                        onPressed: m => { from = m.y; list.heldY = row.y; list.shown = BarItems.order; list.held = row.modelData; }
                        onPositionChanged: m => {
                            if (!row.up) return;
                            list.heldY = Math.max(0, Math.min(list.height - list.rowH, mapToItem(list, 0, m.y).y - from));
                            const to = Math.round(list.heldY / list.rowH), o = list.shown.filter(k => k !== row.modelData);
                            o.splice(to, 0, row.modelData);
                            if (o.join() !== list.shown.join()) list.shown = o;
                        }
                        function drop() { if (!row.up) return; const to = list.shown.indexOf(row.modelData); list.held = ""; BarItems.move(row.modelData, to); list.shown = Qt.binding(() => BarItems.order); }
                        onReleased: drop()
                        onCanceled: drop()
                    }
                    Sym { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "drag_indicator"; size: 16; color: Theme.text3 }
                    Rectangle {
                        x: 34; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; radius: 6; color: row.def.color
                        Sym { anchors.centerIn: parent; text: row.def.icon; size: 16; fill: 1; color: "white" }
                    }
                    Txt { x: 68; anchors.verticalCenter: parent.verticalCenter; text: row.def.name }
                    Toggle { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; checked: Prefs[row.def.key]; onToggled: v => Prefs[row.def.key] = v }
                }
            }
        }
    }
    Group {
        SToggle { label: "App indicators"; sub: "Icons of apps that run in the background"; icon: "apps"; iconColor: "#8e8e93"; key: "barTray" }
        SRow { label: "Order"; SButton { text: "Usual Order"; enabled: Prefs.barOrder.length > 0; onClicked: Prefs.barOrder = [] } }
    }
}
