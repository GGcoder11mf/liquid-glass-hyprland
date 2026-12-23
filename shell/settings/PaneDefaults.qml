import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    readonly property string tool: Quickshell.shellPath("../scripts/defaults.py")
    property var kinds: []
    Component.onCompleted: LoginItems.read()
    Process { id: read; running: true; command: ["python3", "-I", pane.tool, "list"]; stdout: StdioCollector { onStreamFinished: { try { pane.kinds = JSON.parse(text); } catch (e) {} } } }
    Process { id: write; onExited: read.running = true }
    function set(a: var): void { write.command = ["python3", "-I", tool].concat(a); write.running = true; }
    property bool adding: false
    property string filter: ""
    Group {
        title: "Open at Login"
        footer: "These apps open by themselves when you log in. Some programs add themselves here; they only start if you switch them on."
        SRow { visible: LoginItems.list.length === 0; label: "No apps yet"; enabled: false }
        Repeater {
            model: LoginItems.list
            SRow {
                id: it
                required property var modelData
                label: modelData.name; sub: modelData.self ? "Added by the app itself" : ""; image: modelData.icon; icon: modelData.icon ? "" : "apps"; iconColor: "#8e8e93"
                Row {
                    spacing: 10
                    Toggle { visible: it.modelData.self; anchors.verticalCenter: parent.verticalCenter; checked: it.modelData.on; onToggled: v => LoginItems.set(it.modelData.id, v) }
                    Sym { visible: !it.modelData.self; anchors.verticalCenter: parent.verticalCenter; text: "do_not_disturb_on"; size: 18; fill: 1; color: rm.containsMouse ? Theme.red : Theme.text3; MouseArea { id: rm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: LoginItems.set(it.modelData.id, false) } }
                }
            }
        }
        SRow { label: ""; SButton { text: pane.adding ? "Done" : "Add…"; onClicked: { pane.adding = !pane.adding; pane.filter = ""; } } }
        Column {
            visible: pane.adding; width: parent.width; bottomPadding: 6
            SField { x: 10; width: parent.width - 20; placeholder: "Search apps"; input.onTextChanged: pane.filter = input.text; onVisibleChanged: if (visible) { input.text = ""; input.forceActiveFocus(); } }
            ListView {
                y: 6; width: parent.width; height: 228; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: pane.adding ? (pane.filter.trim() ? Apps.search(pane.filter, 30) : Apps.list).filter(e => !LoginItems.has(e.id)) : []
                delegate: SRow {
                    id: ar
                    required property var modelData
                    width: ListView.view.width
                    label: Apps.label(modelData); image: Quickshell.iconPath(modelData.icon, true)
                    SButton { text: "Add"; onClicked: LoginItems.set(ar.modelData.id, true) }
                }
            }
        }
    }
    Group {
        title: "Default Apps"
        footer: "What opens when you double-click a file or follow a link, in every app."
        Repeater {
            model: pane.kinds
            SChoice {
                required property var modelData
                label: modelData.name; icon: modelData.icon; iconColor: "#0a84ff"
                value: modelData.now
                options: modelData.apps.map(a => ({ value: a.id, label: pane.nice(a) }))
                onPicked: v => pane.set(["set", modelData.id, v])
            }
        }
        SRow { label: "This desktop's own apps"; sub: "Files, TextEdit, Preview, Player and Calendar for everything they can open. The browser stays."; SButton { text: "Use All"; onClicked: pane.set(["own"]) } }
    }
    function nice(a: var): string { const e = DesktopEntries.byId(a.id.replace(/\.desktop$/, "")); return e ? Apps.label(e) : a.name; }
}
