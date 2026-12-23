import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

// A widget described by an app or a script: a title and, as far as they came back, a big value, a line, a gauge, rows, or plain text.
Item {
    id: a
    required property var w_
    readonly property bool live: w_.live
    readonly property var def: AppWidgets.info(w_.cfg?.app ?? "")
    property var d: ({})
    property string failed: ""
    readonly property color hue: def?.color ?? Theme.accent
    readonly property bool small: w_.size === "s"
    readonly property var rows: Array.isArray(d.rows) ? d.rows : []
    readonly property var line: Array.isArray(d.line) ? d.line.map(Number).filter(x => isFinite(x)) : []
    readonly property bool active: live && def !== null && !Windows.fullscreen && !Shell.locked
    component T: Txt { color: Desk.ink; style: Desk.clear ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.22) }
    function bin(c: string): string { return c.startsWith("rice-") ? Quickshell.env("HOME") + "/.local/bin/" + c : c; }
    function open(o: var): void {
        const t = o ?? d.open ?? def?.open; if (!t || !live) return;
        if (Array.isArray(t)) Quickshell.execDetached([bin(String(t[0])), ...t.slice(1).map(String)]);
        else if (def?.app === "rice.ripple") Quickshell.execDetached([bin("rice-ripple"), String(t)]);
        else Quickshell.execDetached(["xdg-open", String(t)]);
    }
    Timer { interval: Math.max(5, a.def?.every ?? 60) * 1000; running: a.active; repeat: true; triggeredOnStart: true; onTriggered: run.running = true }
    Process {
        id: run
        command: a.def?.run ?? ["true"]
        running: !a.live && a.def !== null && a.def.gallery !== false         // the gallery shows it once
        environment: ({ MACOS_WIDGET_SIZE: a.w_.size })
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: c => {
            if (c !== 0 && !out.text.trim()) { a.failed = (err.text.trim().split("\n").pop() || "It ended with " + c).slice(0, 120); return; }
            a.failed = "";
            if (out.text === a.was) return;
            a.was = out.text;
            try { const j = JSON.parse(out.text); a.d = j && typeof j === "object" && !Array.isArray(j) ? j : { text: out.text.trim() }; } catch (e) { a.d = { text: out.text.trim().slice(0, 2000) }; }
        }
    }
    property string was: ""

    TapHandler { onTapped: a.open(null) }
    Row { x: 14; y: 11; spacing: 5; Sym { text: a.def?.icon ?? "widgets"; size: 15; fill: 1; color: Desk.clear ? Desk.ink : a.hue } T { text: a.d.title ?? a.def?.name ?? "Widget"; width: Math.min(implicitWidth, a.width - 50); font.pixelSize: 12; font.weight: Font.Bold; color: Desk.clear ? Desk.ink : a.hue } }
    T { visible: !a.def || a.failed !== ""; anchors.centerIn: parent; width: parent.width - 28; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 5; text: a.def ? a.failed : "This widget's app is gone"; color: Desk.ink2; font.pixelSize: 12 }
    Column {
        id: col
        visible: a.failed === ""
        x: 14; y: 34; width: parent.width - 28; spacing: 4
        T { visible: a.d.big !== undefined; width: parent.width; text: String(a.d.big ?? ""); font.family: Theme.display; font.pixelSize: a.small ? 30 : 36; font.weight: Font.Medium; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14 }
        T { visible: a.d.sub !== undefined; width: parent.width; text: String(a.d.sub ?? ""); font.pixelSize: 12; color: Desk.ink2; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Rectangle { visible: a.d.value !== undefined; width: parent.width; height: 6; radius: 3; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10); Rectangle { height: 6; radius: 3; width: Math.max(6, parent.width * Math.max(0, Math.min(1, Number(a.d.value) || 0))); color: a.hue } }
        T { visible: a.d.text !== undefined; width: parent.width; height: Math.min(implicitHeight, a.height - 44); verticalAlignment: Text.AlignTop; text: String(a.d.text ?? ""); wrapMode: Text.Wrap; font.pixelSize: 12; clip: true }
    }
    Shape {
        id: sh
        visible: a.line.length > 1 && a.failed === "" && height > 12; x: 14; width: parent.width - 28; y: col.y + col.height + 6; height: parent.height - y - 14; preferredRendererType: Shape.CurveRenderer
        readonly property real lo: Math.min(...a.line); readonly property real hi: Math.max(...a.line)
        ShapePath { strokeWidth: 2; strokeColor: a.hue; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
            PathPolyline { path: sh.visible ? a.line.map((v, i) => Qt.point(i / (a.line.length - 1) * sh.width, 1 + (1 - (v - sh.lo) / Math.max(1e-9, sh.hi - sh.lo)) * (sh.height - 2))) : [] } }
    }
    T { visible: a.def !== null && a.failed === "" && Array.isArray(a.d.rows) && a.rows.length === 0; anchors.centerIn: parent; width: parent.width - 28; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: a.d.none ?? "Nothing to show"; color: Desk.ink2; font.pixelSize: 12 }
    ListView {
        readonly property real from: a.line.length > 1 ? 9999 : col.visibleChildren.length ? col.y + col.height + 4 : 32
        visible: a.failed === "" && a.rows.length > 0 && from < a.height
        x: 8; y: from; width: parent.width - 16; height: Math.max(0, Math.floor((parent.height - from - 6) / 36) * 36); clip: true; interactive: a.w_.size === "l"; boundsBehavior: Flickable.StopAtBounds
        model: a.rows
        delegate: Item {
            id: r
            required property var modelData
            width: ListView.view.width; height: 36
            opacity: modelData.dim ? 0.5 : 1
            Rectangle { anchors.fill: parent; radius: 10; color: Desk.ink; opacity: rh.hovered && a.live && r.modelData.open !== undefined ? 0.09 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
            Rectangle { visible: !!r.modelData.icon; x: 5; width: 26; height: 26; radius: 8; anchors.verticalCenter: parent.verticalCenter; color: Desk.clear ? Qt.rgba(1, 1, 1, 0.16) : Qt.alpha(a.hue, 0.2); Sym { anchors.centerIn: parent; text: r.modelData.icon ?? ""; size: 16; fill: 1; color: Desk.clear ? Desk.ink : a.hue } }
            T { x: r.modelData.icon ? 38 : 6; y: r.modelData.note || r.modelData.value !== undefined ? 3 : 9; width: parent.width - x - 6; height: 17; text: String(r.modelData.title ?? ""); font.weight: Font.Medium; elide: /\.\w{2,5}$/.test(text) ? Text.ElideMiddle : Text.ElideRight }
            T { x: r.modelData.icon ? 38 : 6; y: 19; width: r.modelData.value !== undefined ? 84 : parent.width - x - 6; height: 14; text: String(r.modelData.note ?? ""); font.pixelSize: 11; color: Desk.ink2 }
            Rectangle { visible: r.modelData.value !== undefined && width > 20; x: 126; width: parent.width - 132; height: 5; radius: 2.5; y: 24; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10); Rectangle { height: 5; radius: 2.5; width: Math.max(5, parent.width * Math.max(0, Math.min(1, Number(r.modelData.value) || 0))); color: a.hue } }
            HoverHandler { id: rh; enabled: a.live }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: a.open(r.modelData.open) }
        }
    }
}
