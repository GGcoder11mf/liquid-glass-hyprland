import QtQuick
import QtMultimedia
import Kit
Frame {
    id: w
    width: 820; height: 540; minimumWidth: 620; minimumHeight: 420
    title: "Voice Memos"
    side: 260
    property string path: ""
    property var peaks: []
    property real len: 0
    property bool trimming: false
    property real ta: 0
    property real tb: 1
    readonly property var memos: { rc.recording; return rc.memos.filter(m => m.name.toLowerCase().includes(q.text.toLowerCase())); }
    readonly property var cur: rc.memos.find(m => m.path === path) ?? null
    function clock(s, d) { const m = Math.floor(s / 60); return String(m).padStart(2, "0") + ":" + (d ? (s % 60).toFixed(1).padStart(4, "0") : String(Math.floor(s % 60)).padStart(2, "0")); }
    function open(p) { mp.stop(); path = p; peaks = []; trimming = false; len = 0; if (p) { mp.source = Sys.url(p); rc.waveform(p); } else mp.source = ""; }
    function rec() { mp.pause(); if (rc.recording) rc.stop(); else rc.start(); }
    function trash(p) { const i = memos.findIndex(m => m.path === p), nx = memos[i + 1] ?? memos[i - 1]; if (p === path) open(""); Sys.trash(p); rc.changed(); if (!path && nx) open(nx.path); }
    Recorder { id: rc; onFinished: p => w.open(p); onFailed: t => w.ask.show({ title: "Recording isn’t possible", text: t, buttons: [{ text: "OK", primary: true, cancel: true }] }); onWave: (p, l, s) => { if (p === w.path) { w.peaks = l; w.len = s; } } }
    MediaPlayer { id: mp; audioOutput: AudioOutput {} onPositionChanged: if (w.trimming && w.len && position / 1000 > w.tb * w.len) { pause(); } }
    onClosing: e => { if (rc.recording) { e.accepted = false; ask.show({ title: "Stop recording?", text: "The recording so far is saved.", buttons: [{ text: "Keep Recording", cancel: true }, { text: "Stop", primary: true, action: () => { rc.stop(); cl.start(); } }] }); } }
    Timer { id: cl; interval: 900; onTriggered: w.close() }
    Component.onCompleted: { if (memos.length) open(memos[0].path); keys.forceActiveFocus(); }
    Item { id: keys; focus: true; Keys.onSpacePressed: rc.recording ? rc.pause(!rc.paused) : mp.playbackState === MediaPlayer.PlayingState ? mp.pause() : mp.play(); Keys.onDeletePressed: if (w.path) w.trash(w.path) }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.rec() }
    Field { id: q; x: 10; y: w.barH; width: w.side - 20; icon: "search"; placeholder: "Search"; clearable: true; onEscaped: keys.forceActiveFocus() }
    ListView {
        id: ml
        x: 8; y: w.barH + 38; width: w.side - 16; height: parent.height - y - 92; clip: true; spacing: 2; model: w.memos; boundsBehavior: Flickable.StopAtBounds
        delegate: Hover { id: m; required property var modelData; width: ml.width; height: 48; radius: 10; active: modelData.path === w.path && !rc.recording; activeColor: Theme.fillPress; Txt { x: 12; y: 6; width: parent.width - 24; text: m.modelData.name; font.weight: Font.DemiBold } Txt { x: 12; y: 25; text: Qt.formatDateTime(m.modelData.time, "d MMM yyyy, hh:mm"); font.pixelSize: 11; color: Theme.text2 } Txt { anchors.right: parent.right; anchors.rightMargin: 12; y: 25; text: Os.bytes(m.modelData.size); font.pixelSize: 11; color: Theme.text3 }
            onClicked: { w.open(modelData.path); keys.forceActiveFocus(); }
            onRightClicked: w.menu.popup([{ text: "Rename…", icon: "edit", action: () => w.ren(modelData) }, { text: "Copy File", icon: "content_copy", action: () => Sys.copyFiles([modelData.path]) }, { text: "Show in Files", icon: "folder", action: () => Sys.reveal(modelData.path) }, { sep: true }, { text: "Move to Trash", icon: "delete", danger: true, action: () => w.trash(modelData.path) }]) }
    }
    ScrollBar { flick: ml }
    function ren(m) { ask.show({ title: "Rename Recording", field: m.name, buttons: [{ text: "Cancel", cancel: true }, { text: "Rename", primary: true, action: n => { const c = m.path === path, r = rc.rename(m.path, n); if (c) open(r); } }] }); }
    // record button
    Item {
        width: w.side; height: 92; anchors.bottom: parent.bottom
        Rectangle { width: parent.width; height: 1; color: Theme.separator }
        Rectangle { anchors.centerIn: parent; width: 58; height: 58; radius: 29; color: "transparent"; border.width: 3; border.color: Theme.text2
            Rectangle { anchors.centerIn: parent; width: rc.recording ? 24 : 46; height: width; radius: rc.recording ? 6 : 23; color: rm.pressed ? Qt.darker("#ff3b30", 1.2) : "#ff3b30"; Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } Behavior on radius { NumberAnimation { duration: Theme.med } } }
            MouseArea { id: rm; anchors.fill: parent; onClicked: { w.rec(); keys.forceActiveFocus(); } } }
        IconBtn { visible: rc.recording; anchors.verticalCenter: parent.verticalCenter; x: parent.width / 2 + 48; width: 34; height: 34; radius: 17; color: Theme.fill; icon: rc.paused ? "mic" : "pause"; fill: 1; tip: rc.paused ? "Continue" : "Pause"; onClicked: rc.pause(!rc.paused) }
        IconBtn { visible: rc.recording; anchors.verticalCenter: parent.verticalCenter; x: parent.width / 2 - 82; width: 34; height: 34; radius: 17; color: Theme.fill; icon: "close"; tip: "Discard"; onClicked: w.ask.show({ title: "Discard this recording?", buttons: [{ text: "Keep Recording", cancel: true }, { text: "Discard", danger: true, primary: true, action: () => rc.cancel() }] }) }
    }
    // recording
    Item {
        visible: rc.recording; x: w.side + 1; width: parent.width - x; height: parent.height
        Txt { width: parent.width; y: 90; horizontalAlignment: Text.AlignHCenter; text: rc.paused ? "Paused" : "Recording"; font.pixelSize: 20; font.weight: Font.Bold; color: rc.paused ? Theme.text2 : "#ff3b30" }
        Graph { x: 40; y: 150; width: parent.width - 80; height: 150; bars: true; max: 1; color: "#ff3b30"; values: { const l = rc.levels.slice(-110); return Array(Math.max(0, 110 - l.length)).fill(0).concat(l); } }
        Txt { width: parent.width; y: 330; horizontalAlignment: Text.AlignHCenter; text: w.clock(rc.seconds, true); font.family: Theme.display; font.pixelSize: 54; font.weight: Font.Light; font.features: ({ "tnum": 1 }) }
    }
    // playback
    Item {
        visible: !rc.recording && !!w.cur; x: w.side + 1; width: parent.width - x; height: parent.height
        Row { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 2; IconBtn { icon: "content_cut"; tip: "Trim"; active: w.trimming; onClicked: { w.trimming = !w.trimming; w.ta = 0; w.tb = 1; } } IconBtn { icon: "edit"; tip: "Rename"; onClicked: w.ren(w.cur) } IconBtn { icon: "folder"; tip: "Show in Files"; onClicked: Sys.reveal(w.path) } IconBtn { icon: "delete"; tip: "Move to Trash"; onClicked: w.trash(w.path) } }
        Txt { x: 40; width: parent.width - 80; y: 84; height: 30; horizontalAlignment: Text.AlignHCenter; text: w.cur ? w.cur.name : ""; font.pixelSize: 22; font.weight: Font.Bold; font.family: Theme.display }
        Txt { width: parent.width; y: 114; horizontalAlignment: Text.AlignHCenter; text: w.cur ? Qt.formatDateTime(w.cur.time, "dddd d MMMM, hh:mm") : ""; color: Theme.text2 }
        Graph {
            id: g; x: 40; y: 156; width: parent.width - 80; height: 130; bars: true; max: 1; values: w.peaks; color: "#ff3b30"; color2: Theme.text3; played: w.len ? mp.position / 1000 / w.len : 0
            MouseArea { anchors.fill: parent; enabled: !w.trimming; function go(m) { mp.position = Math.max(0, Math.min(1, m.x / width)) * mp.duration; } onPressed: m => go(m); onPositionChanged: m => go(m) }
            Item { visible: w.trimming; anchors.fill: parent; Rectangle { x: g.width * w.ta; width: g.width * (w.tb - w.ta); height: parent.height; radius: 6; color: Qt.rgba(1, 0.8, 0, 0.12); border.width: 2; border.color: "#ffcc00" }
                component H: Rectangle { property bool first; width: 12; height: g.height; radius: 4; color: "#ffcc00"; x: g.width * (first ? w.ta : w.tb) - (first ? 0 : 12); Rectangle { anchors.centerIn: parent; width: 2; height: 22; color: "#7a6000" } MouseArea { anchors { fill: parent; margins: -6 } preventStealing: true; onPositionChanged: m => { const f = Math.max(0, Math.min(1, mapToItem(g, m.x, 0).x / g.width)); if (parent.first) { w.ta = Math.min(f, w.tb - 0.02); mp.position = w.ta * mp.duration; } else w.tb = Math.max(f, w.ta + 0.02); } } }
                H { first: true } H { first: false } }
        }
        Txt { x: 40; y: 292; text: w.clock(mp.position / 1000, true); font.pixelSize: 12; color: Theme.text2; font.features: ({ "tnum": 1 }) } Txt { anchors.right: parent.right; anchors.rightMargin: 40; y: 292; text: w.clock(w.len, true); font.pixelSize: 12; color: Theme.text2 }
        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 340; spacing: 18
            IconBtn { width: 44; height: 44; size: 28; icon: "replay_10"; onClicked: mp.position = Math.max(0, mp.position - 10000) }
            IconBtn { width: 52; height: 44; size: 42; fill: 1; icon: mp.playbackState === MediaPlayer.PlayingState ? "pause" : "play_arrow"; onClicked: { if (mp.playbackState === MediaPlayer.PlayingState) mp.pause(); else { if (w.trimming && (mp.position / 1000 >= w.tb * w.len || mp.position / 1000 < w.ta * w.len)) mp.position = w.ta * mp.duration; mp.play(); } } }
            IconBtn { width: 44; height: 44; size: 28; icon: "forward_10"; onClicked: mp.position = Math.min(mp.duration, mp.position + 10000) } }
        Hover { id: sp; anchors.horizontalCenter: parent.horizontalCenter; y: 400; width: 64; height: 28; color: Theme.fill; visible: !w.trimming; Txt { anchors.centerIn: parent; text: mp.playbackRate + "×" } onClicked: w.menu.popupAt(sp, [0.5, 0.75, 1, 1.25, 1.5, 2].map(r => ({ text: r + "×", checked: mp.playbackRate === r, action: () => mp.playbackRate = r }))) }
        Row { visible: w.trimming; anchors.horizontalCenter: parent.horizontalCenter; y: 400; spacing: 8; Btn { text: "Cancel"; onClicked: w.trimming = false } Btn { text: "Save as New Recording"; primary: true; onClicked: { const p = rc.trim(w.path, w.ta * w.len, w.tb * w.len); if (p) w.open(p); } } }
    }
    Column { visible: !rc.recording && !w.cur; x: w.side + (parent.width - w.side - width) / 2; anchors.verticalCenter: parent.verticalCenter; spacing: 10; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "mic"; size: 54; color: Theme.text3 } Txt { text: "Press the red button to record"; color: Theme.text2 } }
}
