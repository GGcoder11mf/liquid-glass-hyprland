pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Widgets that apps and scripts bring along: a small JSON file says what to run, what comes back is shown (README, "Widgets from apps").
Singleton {
    id: root
    property var defs: []
    function info(id: string): var { return defs.find(d => d.id === id) ?? null; }
    function load(): void { p.running = true; }
    Component.onCompleted: load()
    Process {
        id: p
        command: ["python3", Quickshell.shellPath("../scripts/widgets.py"), "defs"]
        stdout: StdioCollector { onStreamFinished: { try { if (text && text !== p.was) { p.was = text; root.defs = JSON.parse(text); } } catch (e) { console.warn("widgets: " + e); } } }
        property string was: ""
    }
}
