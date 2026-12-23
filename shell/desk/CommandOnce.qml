import QtQuick
import Quickshell.Io

Item {
    id: c
    property var command: []
    property bool running: true              // set it again to run it again
    signal out(string t)
    onRunningChanged: if (running) pr.running = true
    Process { id: pr; command: c.command; onRunningChanged: if (!running) c.running = false; Component.onCompleted: running = c.running; stdout: StdioCollector { onStreamFinished: c.out(text.trim()) } }
}
