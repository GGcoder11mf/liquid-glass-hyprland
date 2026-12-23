import QtQuick
import Kit
// Under the toolbar while searching: where, what kind, how new, how big. Saving it makes a smart folder.
Item {
    id: b
    required property var pane
    property bool naming: false
    readonly property var smart: pane.smart
    readonly property bool edited: !!smart && smart.path !== pane.loc
    height: pane.searching ? 40 : 0; visible: height > 0; clip: true
    Behavior on height { enabled: !Theme.still; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    onVisibleChanged: if (!visible) naming = false
    Connections { target: b.pane; function onLocChanged() { b.naming = false; } }
    function name() { naming = true; nf.text = smart?.name ?? guess(); nf.input.forceActiveFocus(); nf.input.selectAll(); }
    function guess() {
        const t = (k, l) => l.find(o => o.v === pane.term(k))?.t ?? "", w = pane.words;
        return [w, t("kind", kinds) || (pane.term("ext") ? pane.term("ext").toUpperCase() : ""), t("modified", times), t("tag", tags)].filter(x => x).join(", ") || "Smart Folder";
    }
    readonly property var kinds: [["image", "Pictures"], ["video", "Videos"], ["audio", "Music"], ["pdf", "PDFs"], ["doc", "Documents"], ["text", "Text"], ["code", "Code"], ["archive", "Archives"], ["folder", "Folders"]].map(x => ({ v: x[0], t: x[1] }))
    readonly property var times: [["today", "Today"], ["yesterday", "Since Yesterday"], ["week", "Last 7 Days"], ["month", "Last 31 Days"], ["year", "Last Year"]].map(x => ({ v: x[0], t: x[1] }))
    readonly property var sizes: [[">1mb", "Over 1 MB"], [">10mb", "Over 10 MB"], [">100mb", "Over 100 MB"], [">1gb", "Over 1 GB"], ["<1mb", "Under 1 MB"]].map(x => ({ v: x[0], t: x[1] }))
    readonly property var tags: pane.tagNames.map(t => ({ v: t.toLowerCase(), t: t, c: pane.tagColors[t] }))
    function where(d) { return d === Os.home ? "Home" : d === "/" ? "Computer" : d.split("/").pop(); }

    component Chip: Item {
        id: c
        property string label
        property string key: ""
        property var opts: []
        readonly property var cur: opts.find(o => o.v === b.pane.term(key))
        property bool on: !!cur || key !== "" && b.pane.term(key) !== ""
        property string text: cur ? cur.t : on ? b.pane.term(key) : label
        property var items: [{ text: "Any", checked: !on, action: () => b.pane.setTerm(key, "") }, { sep: true }].concat(opts.map(o => ({ text: o.t, color: o.c, checked: o === cur, action: () => b.pane.setTerm(key, o.v) })))
        implicitWidth: ct.implicitWidth + 34; implicitHeight: 24
        ControlGlass { knobR_: Qt.rect(0, 0, c.width, c.height); color: c.on ? Theme.accent : Theme.fill; at: Qt.point(cm.mouseX, cm.mouseY); glow: cm.containsMouse ? 0.7 : 0; Behavior on glow { NumberAnimation { duration: Theme.med } } }
        Txt { id: ct; x: 11; anchors.verticalCenter: parent.verticalCenter; text: c.text; font.pixelSize: 12; font.weight: Font.Medium; color: c.on ? Theme.accentInk : Theme.text }
        Sym { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 15; color: c.on ? Theme.accentInk : Theme.text2 }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: b.pane.win.menu.popupAt(c, c.items) }
    }
    Flickable {
        visible: !b.naming
        anchors { left: parent.left; leftMargin: 12; right: keep.left; rightMargin: 8 } height: 40
        contentWidth: row.width; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: contentWidth > width
        Row {
            id: row
            y: 8; spacing: 6
            Chip {
                text: b.where(b.pane.base)
                readonly property var places: [Os.home, b.pane.home, b.pane.base, "/"].filter((d, i, l) => d && l.indexOf(d) === i)
                items: places.map(d => ({ text: b.where(d), icon: d === Os.home ? "home" : d === "/" ? "computer" : "folder", checked: d === b.pane.base, action: () => b.pane.setScope(d) }))
            }
            Chip { label: "Kind"; key: "kind"; opts: b.kinds }
            Chip { label: "Changed"; key: "modified"; opts: b.times }
            Chip { label: "Size"; key: "size"; opts: b.sizes }
            Chip { label: "Tag"; key: "tag"; opts: b.tags }
            Chip { label: "Names"; key: "in"; opts: [{ v: "contents", t: "Contents" }]; items: [{ text: "Names", checked: !on, action: () => b.pane.setTerm("in", "") }, { text: "Contents", checked: on, action: () => b.pane.setTerm("in", "contents") }] }
        }
    }
    Btn {
        id: keep
        visible: !b.naming && b.pane.query !== "" && (!b.smart || b.edited)
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } implicitHeight: 24; width: visible ? implicitWidth : 0
        text: b.edited ? "Update" : "Save…"; activeFocusOnTab: false
        onClicked: if (b.edited) { b.pane.saveSmart(""); b.pane.focusView(); } else b.name()
    }
    Row {
        visible: b.naming
        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8
        function done() { b.pane.saveSmart(nf.text); b.naming = false; b.pane.focusView(); }
        id: nr
        Field { id: nf; width: Math.min(240, b.width - 230); placeholder: "Name of the smart folder"; onAccepted: nr.done(); onEscaped: { b.naming = false; b.pane.focusView(); } }
        Btn { text: "Cancel"; onClicked: { b.naming = false; b.pane.focusView(); } }
        Btn { text: "Save"; primary: true; onClicked: nr.done() }
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.separator }
}
