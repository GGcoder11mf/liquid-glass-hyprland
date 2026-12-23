import QtQuick
import QtQuick.Pdf
import Kit
Item {
    id: p
    property var win
    property string path
    readonly property int page: v.page
    readonly property int pages: doc.pageCount
    property bool side: Os.setting("pdfSide", true)
    property bool finding: false
    onFindingChanged: if (!finding) v.forceActiveFocus()
    function find() { finding = true; ff.input.forceActiveFocus(); ff.input.selectAll(); }
    function goTo() { win.ask.show({ title: "Go to Page", field: String(page + 1), buttons: [{ text: "Cancel", cancel: true }, { text: "Go", primary: true, action: t => { const n = parseInt(t); if (n >= 1 && n <= pages) v.go(n - 1); } }] }); }
    function info() { const r = [["Pages", String(pages)]]; if (doc.title) r.push(["Title", doc.title]); if (doc.author) r.push(["Author", doc.author]); if (doc.producer) r.push(["Made with", doc.producer]); const s = doc.pagePointSize(0); r.push(["Page size", `${Math.round(s.width / 72 * 25.4)} × ${Math.round(s.height / 72 * 25.4)} mm`]); return r; }
    readonly property Component tools: Row {
        spacing: 2
        IconBtn { icon: "side_navigation"; tip: "Pages"; active: p.side; onClicked: { p.side = !p.side; Os.setSetting("pdfSide", p.side); } }
        IconBtn { icon: "zoom_out"; tip: "Zoom out"; onClicked: v.zoom(v.scale_ / 1.2) } IconBtn { icon: "width_full"; tip: "Fit width"; onClicked: v.fitWidth() } IconBtn { icon: "fit_page"; tip: "Fit page"; onClicked: v.fitPage() } IconBtn { icon: "zoom_in"; tip: "Zoom in"; onClicked: v.zoom(v.scale_ * 1.2) }
        IconBtn { icon: "rotate_right"; tip: "Rotate"; onClicked: v.turn = (v.turn + 90) % 360 } IconBtn { icon: "content_copy"; tip: "Copy selected text"; enabled: v.selectedText !== ""; onClicked: v.sel?.copyToClipboard() } IconBtn { icon: "search"; tip: "Find"; active: p.finding; onClicked: p.finding ? p.finding = false : p.find() }
    }
    // the page view takes the keyboard focus, so these are shortcuts
    component Key: Shortcut { enabled: p.visible && !p.win.ask.open }
    readonly property bool free: !ff.input.activeFocus && !win.ask.open
    Key { sequence: "Ctrl+F"; onActivated: p.find() } Key { sequence: "Ctrl+G"; onActivated: p.goTo() } Key { sequence: "Ctrl+P"; onActivated: Os.run("lp", [p.path]) }
    Key { sequences: ["Ctrl++", "Ctrl+="]; onActivated: v.zoom(v.scale_ * 1.2) } Key { sequence: "Ctrl+-"; onActivated: v.zoom(v.scale_ / 1.2) } Key { sequence: "Ctrl+0"; onActivated: v.fitWidth() }
    Key { sequence: "Ctrl+C"; enabled: p.free; onActivated: v.sel?.copyToClipboard() } Key { sequence: "Ctrl+A"; enabled: p.free; onActivated: v.sel?.selectAll() }
    Key { sequences: ["Right", "PgDown", "Space"]; enabled: p.free; onActivated: v.go(Math.min(p.pages - 1, p.page + 1)) } Key { sequences: ["Left", "PgUp"]; enabled: p.free; onActivated: v.go(Math.max(0, p.page - 1)) }
    Key { sequence: "Down"; enabled: p.free; onActivated: v.scroll(60) } Key { sequence: "Up"; enabled: p.free; onActivated: v.scroll(-60) } Key { sequence: "Home"; enabled: p.free; onActivated: v.go(0) } Key { sequence: "End"; enabled: p.free; onActivated: v.go(p.pages - 1) }
    Key { sequence: "Escape"; enabled: p.free && !p.win.menu.open; onActivated: if (p.finding) p.finding = false; else p.win.setFull(false) }
    PdfDocument { id: doc; source: p.path ? Sys.url(p.path) : ""; onPasswordRequired: pw.start() }
    Timer { id: pw; interval: 0; onTriggered: p.win.ask.show({ title: "This PDF is protected", text: "Enter its password to open it.", field: "", placeholder: "Password", buttons: [{ text: "Cancel", cancel: true }, { text: "Open", primary: true, action: t => doc.password = t }] }) }
    ListView {
        id: th
        visible: p.side; width: 150; height: parent.height; clip: true; model: doc.status === PdfDocument.Ready ? doc.pageCount : 0; spacing: 6; topMargin: 10; bottomMargin: 10; boundsBehavior: Flickable.StopAtBounds
        currentIndex: p.page; highlightFollowsCurrentItem: true; onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Item {
            id: t
            required property int index
            readonly property size s: doc.pagePointSize(index)
            width: 150; height: 104 * s.height / Math.max(1, s.width) + 26
            Rectangle { anchors { fill: pi; margins: -4 } radius: 6; color: "transparent"; border.width: 3; border.color: Theme.accent; visible: p.page === t.index }
            Rectangle { anchors.fill: pi; color: "white" }
            PdfPageImage { id: pi; x: 23; y: 4; width: 104; height: t.height - 26; document: doc; currentFrame: t.index; asynchronous: true; sourceSize.width: 208; fillMode: Image.PreserveAspectFit }
            Txt { anchors.bottom: parent.bottom; width: parent.width; height: 18; horizontalAlignment: Text.AlignHCenter; text: t.index + 1; font.pixelSize: 11; color: Theme.text2 }
            TapHandler { onTapped: v.go(t.index) }
        }
    }
    ScrollBar { visible: p.side && ratio < 0.999; flick: th }
    Rectangle { visible: p.side; x: 150; width: 1; height: parent.height; color: Theme.separator }
    PdfPages { id: v; x: p.side ? 151 : 0; y: p.finding ? 42 : 0; width: parent.width - x; height: parent.height - y; document: doc; find: p.finding ? ff.text : ""; zoomFit: 1; onMenu: p.win.picMenu() }
    Rectangle {
        visible: p.finding; x: v.x; width: v.width; height: 42; color: "transparent"
        Row { x: 12; y: 7; spacing: 6; Field { id: ff; width: 260; icon: "search"; placeholder: "Find in document"; onAccepted: v.results.currentResult++; onEscaped: { p.finding = false; text = ""; } } IconBtn { icon: "expand_less"; tip: "Previous"; onClicked: v.results.currentResult-- } IconBtn { icon: "expand_more"; tip: "Next"; onClicked: v.results.currentResult++ } Txt { height: 28; color: Theme.text2; text: ff.text === "" ? "" : v.results.count ? `${v.results.currentResult + 1} of ${v.results.count}` : "Not found" } }
    }
    Txt { anchors.centerIn: v; visible: doc.status === PdfDocument.Error; text: "This PDF can’t be opened"; color: Theme.text2 }
}
