pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool full: false
    function empty(): void { Quickshell.execDetached(["gio", "trash", "--empty"]); }   // the inotify watcher picks the change up
    // event-driven: inotify on the Trash folder (no process spawned every few seconds); slow fallback poll
    Timer { id: poll; interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: check.running = true }
    Timer { id: soon; interval: 150; onTriggered: check.running = true }
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "--", "sh", "-c", "d=\"$HOME/.local/share/Trash/files\"; mkdir -p \"$d\"; exec setpriv --pdeathsig TERM -- inotifywait -mq -e create,delete,moved_to,moved_from \"$d\""]
        stdout: SplitParser { onRead: soon.restart() }
    }
    Process {
        id: check
        command: ["sh", "-c", "ls -A \"$HOME/.local/share/Trash/files\" 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: root.full = text.trim() !== "" }
    }
}
