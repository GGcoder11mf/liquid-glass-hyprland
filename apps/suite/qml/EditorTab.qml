import QtQuick
import Kit
Item {
    id: t
    property var app
    property alias file: file
    property alias edit: te
    property bool preview: false
    property int cur: te.cursorPosition
    property var pos: ({ line: 1, column: 1, lines: 1 })
    property var st: ({ words: 0, chars: 0 })
    readonly property bool blank: file.path === "" && te.length === 0
    TextFile { id: file; document: te.textDocument; dark: Theme.dark; onEdited: slow.restart(); onStateChanged: t.app.bump() }
    function upd() { pos = file.where(te.cursorPosition); }
    function reveal(p) { te.cursorPosition = p; follow(); }
    function follow() {
        const r = te.cursorRectangle, y = r.y + te.y, x = r.x;
        if (y < fl.contentY + 8) fl.contentY = Math.max(0, y - 40);
        else if (y + r.height > fl.contentY + fl.height - 12) fl.contentY = Math.min(Math.max(0, fl.contentHeight - fl.height), y + r.height - fl.height + 40);
        if (!t.app.wrap) { if (x < fl.contentX + 10) fl.contentX = Math.max(0, x - 60); else if (x > fl.contentX + fl.width - 30) fl.contentX = Math.max(0, x - fl.width + 90); }
    }
    function goLine(n) { te.cursorPosition = file.lineStart(n); fl.contentY = Math.max(0, Math.min(fl.contentHeight - fl.height, te.cursorRectangle.y - fl.height / 3)); te.forceActiveFocus(); }
    function sel(r) { if (r && r.length === 2) te.select(r[0], r[1]); }
    Timer { id: slow; interval: 250; onTriggered: { t.st = file.stats(te.selectionStart, te.selectionEnd); if (t.preview) md.text = te.text; } }
    Component.onCompleted: { slow.restart(); }
    onPreviewChanged: if (preview) md.text = te.text
    Gutter {
        id: gut
        visible: t.app.numbers
        width: visible ? nw.advanceWidth("0") * digits + 28 : 14; height: parent.height
        document: te.textDocument; scrollY: fl.contentY - te.topPadding; line: t.pos.line ?? 1
        color: Theme.text3; strong: Theme.text; font: Qt.font({ family: te.font.family, pixelSize: Math.max(9, te.font.pixelSize - 2) })
    }
    FontMetrics { id: nw; font: gut.font }
    Flickable {
        id: fl
        x: gut.width; width: (t.preview ? parent.width / 2 : parent.width) - x; height: parent.height
        clip: true; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds
        contentWidth: t.app.wrap ? width : Math.max(width, te.contentWidth + 40)
        contentHeight: Math.max(height, te.contentHeight + 20 + height * 0.4)
        TapHandler { onTapped: { te.forceActiveFocus(); if (point.position.y > te.contentHeight + 10) te.cursorPosition = te.length; } }
        Rectangle { visible: te.activeFocus && te.selectionStart === te.selectionEnd; y: te.cursorRectangle.y; width: Math.max(fl.width, fl.contentWidth); height: te.cursorRectangle.height; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03) }
        TextEdit {
            id: te
            width: t.app.wrap ? fl.width : fl.contentWidth
            topPadding: 10; bottomPadding: 10; leftPadding: 4; rightPadding: 16
            textFormat: TextEdit.PlainText
            wrapMode: t.app.wrap ? TextEdit.Wrap : TextEdit.NoWrap
            font.family: t.app.font; font.pixelSize: t.app.fontPx
            color: Theme.text; selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.38); selectedTextColor: Theme.text
            selectByMouse: true; persistentSelection: true
            tabStopDistance: nw2.advanceWidth("0") * file.tabWidth
            renderType: Text.NativeRendering
            onCursorPositionChanged: { t.upd(); if (activeFocus) t.follow(); }
            onSelectionStartChanged: slow.restart()
            onSelectionEndChanged: slow.restart()
            Keys.onTabPressed: e => { if (selectionStart !== selectionEnd) t.sel(file.indent(selectionStart, selectionEnd, 1)); else insert(cursorPosition, file.tabWidth === 8 ? "\t" : " ".repeat(file.tabWidth - (t.pos.column - 1) % file.tabWidth)); }
            Keys.onBacktabPressed: t.sel(file.indent(selectionStart, selectionEnd, -1))
            Keys.onReturnPressed: { if (selectionStart !== selectionEnd) remove(selectionStart, selectionEnd); cursorPosition = file.newline(cursorPosition); }
            Keys.onEscapePressed: t.app.closeFind()
            HoverHandler { cursorShape: Qt.IBeamCursor }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: t.app.editMenu() }
        }
        FontMetrics { id: nw2; font: te.font }
        WheelHandler { acceptedModifiers: Qt.ControlModifier; onWheel: e => t.app.zoom(e.angleDelta.y > 0 ? 1 : -1) }
    }
    ScrollBar { flick: fl }
    Rectangle { visible: t.preview; x: parent.width / 2; width: 1; height: parent.height; color: Theme.separator }
    Flickable {
        id: mf
        visible: t.preview; x: parent.width / 2 + 1; width: parent.width / 2 - 1; height: parent.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        contentHeight: md.implicitHeight + 40
        TextEdit { id: md; x: 22; y: 16; width: mf.width - 44; readOnly: true; selectByMouse: true; textFormat: TextEdit.MarkdownText; wrapMode: Text.Wrap; font.family: Theme.font; font.pixelSize: 14; color: Theme.text; selectionColor: Theme.accent; onLinkActivated: u => Os.open(u) }
    }
    ScrollBar { visible: t.preview; flick: mf }
}
