import QtQuick
import Quickshell.Io

Item {
    id: c
    property var command: []
    signal out(string t)
    Process { command: c.command; running: true; stdout: StdioCollector { onStreamFinished: c.out(text.trim()) } }
}
