import QtQuick
// Menu rows from a plain model: { text, shortcut, icon, image, color, checked, enabled, action, sub:[…] } · { sep: true } · { header }
Item {
    id: root
    property var items: []
    property int current: -1
    // A popup that has just opened is told the pointer's place in the window below it, and would light up some other row.
    // It says so again with every frame, so nothing counts until the place changes.
    property var stale: null
    property bool deaf: false
    function settle() { current = -1; stale = null; deaf = true; }
    function real(it, x, y) {
        if (!deaf) return true;
        const p = it.mapToItem(root, x, y);
        if (!stale) { stale = p; return false; }
        if (Math.abs(p.x - stale.x) + Math.abs(p.y - stale.y) < 1) return false;
        deaf = false; return true;
    }
    property real minWidth: 190
    signal activated(var item)
    signal openSub(var item, real y)
    signal closeSub
    readonly property bool hasChecks: items.some(i => i.checked !== undefined)
    readonly property bool hasIcons: items.some(i => (i.icon && Theme.menuIcons) || i.image || i.color)
    readonly property real leftPad: 11 + (hasChecks ? 14 : 0) + (hasIcons ? 25 : 0)
    readonly property real contentW: {
        let w = 0;
        for (const it of items) if (!it.sep) w = Math.max(w, Math.min(380, fm.advanceWidth(it.text ?? it.header ?? "")) + (it.shortcut ? fm.advanceWidth(it.shortcut) + 28 : 0) + (it.sub ? 26 : 0));
        return w;
    }
    implicitWidth: Math.max(minWidth, Math.ceil(leftPad + contentW + 24))
    implicitHeight: col.implicitHeight + 10
    FontMetrics { id: fm; font.family: Theme.font; font.pixelSize: Theme.md; font.weight: Font.Medium }
    function ok(i) { const it = items[i]; return it && !it.sep && !it.header && it.enabled !== false; }
    function move(d) { let i = current < 0 && d < 0 ? 0 : current; for (let n = 0; n < items.length; n++) { i = (i + d + items.length) % items.length; if (ok(i)) { current = i; return; } } }
    function trigger(i) { const it = items[i]; if (!ok(i)) return; if (it.sub) openSub(it, rows.itemAt(i).y); else activated(it); }
    Column {
        id: col
        x: 5; y: 5; width: root.width - 10
        Repeater {
            id: rows
            model: root.items
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool on: root.ok(index)
                readonly property bool hot: root.current === index && on
                readonly property color ink: hot ? Theme.accentInk : on ? Theme.text : Theme.text3
                width: col.width; height: modelData.sep ? 11 : modelData.header !== undefined ? 22 : 24
                Rectangle { visible: !!row.modelData.sep; x: 11; width: parent.width - 22; anchors.verticalCenter: parent.verticalCenter; height: 1; color: Theme.separator }
                Rectangle { visible: row.hot; anchors.fill: parent; radius: 8; color: Theme.accent }
                Txt { visible: row.modelData.header !== undefined; x: 10; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.header ?? ""; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.text2 }
                Sym { visible: row.modelData.checked === true; x: 7; anchors.verticalCenter: parent.verticalCenter; size: 14; weight: 600; text: "check"; color: row.ink }
                Item {
                    x: 12 + (root.hasChecks ? 14 : 0); width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                    Sym { visible: !!row.modelData.icon && Theme.menuIcons; anchors.centerIn: parent; size: 17; text: row.modelData.icon ?? ""; color: row.ink }
                    Image { visible: !!row.modelData.image; anchors.fill: parent; source: row.modelData.image ?? ""; sourceSize: Qt.size(32, 32); mipmap: true }
                    Rectangle { visible: !!row.modelData.color; anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: row.modelData.color ?? "transparent" }
                }
                Txt { visible: !!row.modelData.text; x: root.leftPad; width: parent.width - x - (sc.visible ? sc.width + 18 : 0) - (row.modelData.sub ? 24 : 8); anchors.verticalCenter: parent.verticalCenter; text: row.modelData.text ?? ""; font.weight: Font.Medium; color: row.modelData.danger && !row.hot ? Theme.red : row.ink }
                Txt { id: sc; visible: !!row.modelData.shortcut; anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter } text: row.modelData.shortcut ?? ""; color: row.hot ? Theme.accentInk : Theme.text3 }
                Sym { visible: !!row.modelData.sub; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } size: 16; text: "chevron_right"; color: row.hot ? Theme.accentInk : Theme.text2 }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: if (root.real(this, mouseX, mouseY)) over()
                    onPositionChanged: if (root.real(this, mouseX, mouseY) && root.current !== row.index) over()
                    function over() { if (!row.on) { root.current = -1; root.closeSub(); return; } root.current = row.index; if (row.modelData.sub) root.openSub(row.modelData, row.y); else root.closeSub(); }
                    onClicked: root.trigger(row.index)
                }
            }
        }
    }
}
