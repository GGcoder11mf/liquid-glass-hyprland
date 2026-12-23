import QtQuick
import Quickshell
import qs.services

// Renders a macOS menu from a plain JS model:
//   { text, shortcut?, icon?, image?, checked?, enabled?, action?, sub?: [...] }  ·  { sep: true }  ·  { header: "Title" }
// Highlight follows the pointer and the arrow keys; Return activates; → opens a submenu.
Item {
    id: root
    property var items: []
    property int current: -1
    property real minWidth: 200
    signal activated(var item)
    signal openSub(var item, real y)
    signal closeSub()

    readonly property bool hasChecks: items.some(i => i.checked !== undefined)
    readonly property bool hasIcons: items.some(i => (i.icon && Prefs.menuIcons) || i.image)
    readonly property real leftPad: 11 + (hasChecks ? 14 : 0) + (hasIcons ? 25 : 0)
    readonly property real contentW: {
        let w = 0;
        for (const it of items) {
            if (it.sep) continue;
            const t = fmBold.advanceWidth(it.text ?? it.header ?? "");
            const s = it.shortcut ? fm.advanceWidth(it.shortcut) + 28 : 0;
            w = Math.max(w, t + s + (it.sub ? 26 : 0));
        }
        return w;
    }
    implicitWidth: Math.max(minWidth, Math.ceil(leftPad + contentW + 12 + 2 * Theme.menuPad))
    implicitHeight: col.implicitHeight + 2 * Theme.menuPad

    FontMetrics { id: fmBold; font.family: Theme.font; font.pixelSize: Theme.textMd; font.weight: Font.Medium }
    FontMetrics { id: fm; font.family: Theme.font; font.pixelSize: Theme.textMd }

    function selectable(i) { const it = items[i]; return it && !it.sep && !it.header && it.enabled !== false; }
    function move(d) {
        let i = current;
        for (let n = 0; n < items.length; n++) {
            i = (i + d + items.length) % items.length;
            if (selectable(i)) { current = i; return; }
        }
    }
    function trigger(i) {
        if (blink.running) return;
        const it = items[i];
        if (!it || !selectable(i)) return;
        if (it.sub) { openSub(it, rows.itemAt(i)?.y ?? 0); return; }
        // the chosen entry blinks once before the menu goes, as on a Mac
        if (Prefs.reduceMotion) { activated(it); return; }
        current = i; picked = it; blink.restart();
    }
    property var picked: null
    property bool dark: false
    onItemsChanged: { blink.stop(); dark = false; }
    SequentialAnimation {
        id: blink
        ScriptAction { script: root.dark = true }
        PauseAnimation { duration: 50 }
        ScriptAction { script: root.dark = false }
        PauseAnimation { duration: 60 }
        ScriptAction { script: { const it = root.picked; root.picked = null; if (it) root.activated(it); } }
    }

    Column {
        id: col
        x: Theme.menuPad
        y: Theme.menuPad
        width: root.width - 2 * Theme.menuPad

        Repeater {
            id: rows
            model: root.items

            Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool sep: !!modelData.sep
                readonly property bool header: modelData.header !== undefined
                readonly property bool enabled: !sep && !header && modelData.enabled !== false
                readonly property bool hot: root.current === index && enabled && !root.dark
                width: col.width
                height: sep ? 11 : header ? 22 : Theme.menuItemH

                Rectangle {
                    visible: row.sep
                    x: 11; width: parent.width - 22
                    anchors.verticalCenter: parent.verticalCenter
                    height: 1
                    color: Theme.separator
                }
                Rectangle {
                    visible: row.hot
                    anchors.fill: parent
                    radius: Theme.radiusMenu - Theme.menuPad
                    color: Theme.accent
                }
                Txt {
                    visible: row.header
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.header ?? ""
                    font.pixelSize: Theme.textSm
                    font.weight: Font.DemiBold
                    color: Theme.text2
                }
                Sym {
                    visible: modelData.checked === true
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14; weight: 600
                    text: "check"
                    color: row.hot ? Theme.accentInk : Theme.text
                }
                Item {
                    visible: !!((modelData.icon && Prefs.menuIcons) || modelData.image)
                    x: 12 + (root.hasChecks ? 14 : 0)
                    width: 16; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    Sym {
                        visible: !!modelData.icon && Prefs.menuIcons
                        anchors.centerIn: parent
                        size: 17
                        text: modelData.icon ?? ""
                        color: row.hot ? Theme.accentInk : row.enabled ? Theme.text : Theme.text3
                    }
                    Image {
                        visible: !!modelData.image
                        anchors.fill: parent
                        source: modelData.image ?? ""
                        sourceSize: Qt.size(32, 32)
                        smooth: true
                        mipmap: true
                    }
                }
                Txt {
                    visible: !row.sep && !row.header
                    x: root.leftPad
                    width: parent.width - x - (shortTxt.visible ? shortTxt.width + 18 : 0) - (arrow.visible ? 24 : 8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.text ?? ""
                    font.weight: Font.Medium
                    color: row.hot ? Theme.accentInk : row.enabled ? Theme.text : Theme.text3
                }
                Txt {
                    id: shortTxt
                    visible: !!modelData.shortcut
                    anchors.right: parent.right
                    anchors.rightMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.shortcut ?? ""
                    color: row.hot ? Theme.accentInk : Theme.text3
                }
                Sym {
                    id: arrow
                    visible: !!modelData.sub
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    size: 16
                    text: "chevron_right"
                    color: row.hot ? Theme.accentInk : Theme.text2
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        if (!row.enabled) return;
                        root.current = row.index;
                        if (row.modelData.sub) root.openSub(row.modelData, row.y);
                        else root.closeSub();
                    }
                    onClicked: root.trigger(row.index)
                }
            }
        }
    }
}
