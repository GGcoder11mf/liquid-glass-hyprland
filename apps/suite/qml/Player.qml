import QtQuick
import QtMultimedia
import Kit
Frame {
    id: w
    width: 960; height: 600; minimumWidth: 320; minimumHeight: 180
    title: name || "Player"
    dim: video ? "black" : "transparent"
    property var list: []
    property int at: -1
    property bool side: false
    property bool full: false
    property bool pip: false
    property string repeat: Os.setting("repeat", "off")      // off all one
    property bool shuffle: Os.setting("shuffle", false)
    property var order: []
    property var subs: []
    property string subFile: ""
    property real subShift: 0
    property bool subsOn: true
    property var was: ({})
    readonly property var item: list[at] ?? null
    readonly property bool video: mp.hasVideo
    readonly property string name: item ? (mp.metaData.stringValue(MediaMetaData.Title) || item.name) : ""
    readonly property string artist: item ? (mp.metaData.stringValue(MediaMetaData.ContributingArtist) || mp.metaData.stringValue(MediaMetaData.AlbumArtist)) : ""
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState
    property string art: ""
    onRepeatChanged: Os.setSetting("repeat", repeat)
    onShuffleChanged: { Os.setSetting("shuffle", shuffle); mix(); }
    function mix() { const o = list.map((_, i) => i); if (shuffle) { for (let i = o.length - 1; i > 0; i--) { const k = Math.floor(Math.random() * (i + 1)); [o[i], o[k]] = [o[k], o[i]]; } if (at >= 0) { o.splice(o.indexOf(at), 1); o.unshift(at); } } order = o; }
    function clock(ms) { const s = Math.max(0, Math.floor(ms / 1000)), h = Math.floor(s / 3600); return (h ? h + ":" + String(Math.floor(s / 60) % 60).padStart(2, "0") : Math.floor(s / 60)) + ":" + String(s % 60).padStart(2, "0"); }
    function add(paths, play) { const l = bus.expand(paths); if (!l.length) { if (paths.length) ask.show({ title: "Nothing to play", text: "There is no music or video there.", buttons: [{ text: "OK", primary: true, cancel: true }] }); return; } const n = list.length; list = play ? l : list.concat(l); mix(); if (play || at < 0) { let i = 0; if (paths.length === 1 && l.length === 1) { } start(play ? i : n); } if (list.length > 1 && !video && !pip) side = true; }
    function start(i) { if (at >= 0) remember(); at = i; art = ""; subs = []; subFile = ""; subShift = 0; if (!item) { mp.stop(); mp.source = ""; return; } if (shuffle && !order.length) mix(); mp.source = Sys.url(item.path); mp.play(); const f = bus.subtitleFiles(item.path); if (f.length) loadSub(f[0]); const p = (Os.setting("positions", {}))[item.path]; if (p) resume = p; }
    property real resume: 0
    function remember() { if (!item || !mp.hasVideo && mp.duration < 1200000) return; const m = Os.setting("positions", {}), d = mp.duration; delete m[item.path]; if (mp.position > 60000 && mp.position < d - 60000) m[item.path] = mp.position; const k = Object.keys(m); while (k.length > 100) delete m[k.shift()]; Os.setSetting("positions", m); }
    function next(auto) { if (!list.length) return; if (auto && repeat === "one") { mp.position = 0; mp.play(); return; } const k = order.indexOf(at) + 1; if (k < order.length) start(order[k]); else if (repeat === "all" || !auto) start(order[0]); }
    function prev() { if (mp.position > 4000 || !list.length) { seek(0); return; } const k = order.indexOf(at) - 1; start(order[k < 0 ? order.length - 1 : k]); }
    function seek(ms) { mp.position = Math.max(0, Math.min(mp.duration, ms)); bus.seeked(mp.position); osd(clock(ms)); }
    function toggle() { if (!item) return openDialog(); playing ? mp.pause() : mp.play(); }
    function loadSub(f) { subs = bus.subtitles(f); subFile = f; subsOn = true; }
    function osd(t) { if (full || pip || video) { os_.text = t; ot.restart(); } }
    // the picture on the screen right now, as a file with your screenshots
    function frame() { if (!video || !item) return; osd("Saving…"); Os.quick("frame", [item.path, (mp.position / 1000).toFixed(3)], (ok, out, err) => { osd(ok ? "Frame saved to Screenshots" : err || "That didn’t work"); if (ok) Os.shell(["shell", "event", "image", "Frame Saved", Sys.baseName(out.trim())]); }); }
    function openDialog(more) { picker.show({ mode: "open", multi: true, title: more ? "Add to Playlist" : "Open Music or Video", dir: item ? Sys.dirName(item.path) : Sys.folder("movies"), globs: ["*.mp4", "*.mkv", "*.webm", "*.mov", "*.avi", "*.m4v", "*.wmv", "*.flv", "*.mpg", "*.mpeg", "*.ts", "*.3gp", "*.mp3", "*.flac", "*.m4a", "*.aac", "*.ogg", "*.oga", "*.opus", "*.wav", "*.wma", "*.aiff", "*.m3u", "*.m3u8"], done: l => add(l, !more) }); }
    function setFull(on) { if (on === full) return; if (on && pip) setPip(false); full = on; Os.fullscreen(); }
    Timer { id: corner; interval: 150; onTriggered: Sys.hypr(`hl.dsp.window.move({ x = ${w.screen.virtualX + w.screen.width - w.width - 24}, y = ${w.screen.virtualY + w.screen.height - w.height - 100} })`) }
    // small window that stays on top of every desktop
    function setPip(on) {
        if (on === pip) return; if (on && full) setFull(false);
        if (on) { was = { w: width, h: height }; pip = true; side = false; const r = video && vo.sourceRect.width > 0 ? vo.sourceRect.height / vo.sourceRect.width : 0.6; Sys.hypr("hl.dsp.window.resize({ x = 420, y = " + Math.round(420 * r) + " })"); corner.restart(); Sys.hypr("hl.dsp.window.pin()"); }
        else { pip = false; Sys.hypr("hl.dsp.window.pin()"); Sys.hypr(`hl.dsp.window.resize({ x = ${was.w}, y = ${was.h} })`); Sys.hypr("hl.dsp.window.center()"); }
    }
    onClosing: { remember(); bus.awake(false, ""); }
    Component.onCompleted: { const a = Sys.args.filter(x => !x.startsWith("-")); if (a.length) add(a, true); keys.forceActiveFocus(); }
    Connections { target: Os; function onCommand(a) { a = a.filter(x => !x.startsWith("-")); if (a.length) w.add(a, true); } }
    MediaPlayer {
        id: mp
        audioOutput: AudioOutput { id: ao; volume: Os.setting("volume", 1); onVolumeChanged: Os.setSetting("volume", volume); onMutedChanged: w.push() }
        videoOutput: vo
        onMediaStatusChanged: { if (mediaStatus === MediaPlayer.EndOfMedia) { w.next(true); } if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) { if (w.resume > 0) { const p = w.resume; w.resume = 0; mp.position = p; w.osd("Continuing at " + w.clock(p)); } } if (mediaStatus === MediaPlayer.InvalidMedia) w.bad(); }
        onErrorOccurred: (e, t) => { w.why = t; }
        onPlaybackStateChanged: { Qt.callLater(w.wake); w.push(); }
        onHasVideoChanged: Qt.callLater(w.wake)
        onMetaDataChanged: { const a = metaData.value(MediaMetaData.CoverArtImage) ?? metaData.value(MediaMetaData.ThumbnailImage); w.art = a && w.item && !hasVideo ? bus.cover(a, w.item.path) : ""; w.push(); }
        onDurationChanged: w.push()
        onPlaybackRateChanged: w.push()
    }
    property string why: ""
    function wake() { bus.awake(playing && video, "Playing a video"); }
    function bad() { ask.show({ title: `“${item ? item.name : "This file"}” can’t be played`, text: why, buttons: [{ text: "OK", primary: true, cancel: true, action: () => { if (list.length > 1 && order.indexOf(at) < order.length - 1) next(false); } }] }); }
    function push() { Qt.callLater(tell); }
    function tell() { bus.state = { status: !item ? "Stopped" : mp.playbackState === MediaPlayer.PlayingState ? "Playing" : mp.playbackState === MediaPlayer.PausedState ? "Paused" : "Stopped", title: name, artist: artist, album: mp.metaData.stringValue(MediaMetaData.AlbumTitle), art: art, length: mp.duration, position: mp.position, volume: ao.muted ? 0 : ao.volume, rate: mp.playbackRate, index: at, canNext: list.length > 1, canPrev: list.length > 1 }; }
    Timer { interval: 1000; running: w.playing; repeat: true; onTriggered: w.push() }
    PlayerBus { id: bus; onCommand: (c, v) => { if (c === "toggle") w.toggle(); else if (c === "play") mp.play(); else if (c === "pause") mp.pause(); else if (c === "stop") mp.stop(); else if (c === "next") w.next(false); else if (c === "prev") w.prev(); else if (c === "seek") w.seek(v); else if (c === "seekby") w.seek(mp.position + v); else if (c === "volume") ao.volume = Math.max(0, Math.min(1, v)); else if (c === "rate") mp.playbackRate = Math.max(0.25, Math.min(4, v)); } }
    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            e.accepted = true; const s = e.modifiers & Qt.ShiftModifier, c = e.modifiers & Qt.ControlModifier; poke();
            if (c && e.key === Qt.Key_O) w.openDialog(); else if (c && e.key === Qt.Key_L) w.side = !w.side; else if (c) e.accepted = false;
            else if (e.key === Qt.Key_Space || e.key === Qt.Key_K) w.toggle();
            else if (e.key === Qt.Key_Left) w.seek(mp.position - (s ? 60000 : 5000)); else if (e.key === Qt.Key_Right) w.seek(mp.position + (s ? 60000 : 5000));
            else if (e.key === Qt.Key_J) w.seek(mp.position - 10000); else if (e.key === Qt.Key_L) w.seek(mp.position + 10000);
            else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) { ao.muted = false; ao.volume = Math.max(0, Math.min(1, ao.volume + (e.key === Qt.Key_Up ? 0.05 : -0.05))); w.osd("Volume " + Math.round(ao.volume * 100) + "%"); }
            else if (e.key === Qt.Key_M) ao.muted = !ao.muted; else if (e.key === Qt.Key_F || e.key === Qt.Key_F11) w.setFull(!w.full); else if (e.key === Qt.Key_P) w.setPip(!w.pip); else if (e.key === Qt.Key_N) w.next(false); else if (e.key === Qt.Key_B) w.prev();
            else if (e.key === Qt.Key_BracketLeft || e.key === Qt.Key_BracketRight) { mp.playbackRate = Math.max(0.25, Math.min(4, Math.round((mp.playbackRate + (e.key === Qt.Key_BracketLeft ? -0.25 : 0.25)) * 4) / 4)); w.osd("Speed " + mp.playbackRate + "×"); }
            else if (e.key === Qt.Key_S && s) w.frame();
            else if (e.key === Qt.Key_S) { w.subsOn = !w.subsOn; w.osd(w.subsOn ? "Subtitles on" : "Subtitles off"); } else if (e.key === Qt.Key_Home) w.seek(0);
            else if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9) w.seek(mp.duration * (e.key - Qt.Key_0) / 10);
            else if (e.key === Qt.Key_Escape) { if (w.full) w.setFull(false); else if (w.pip) w.setPip(false); else e.accepted = false; } else e.accepted = false;
        }
    }
    // controls hide by themselves over video
    property bool awake: true
    function poke() { awake = true; hide.restart(); }
    Timer { id: hide; interval: 2400; onTriggered: if (w.video && w.playing && !bh.hovered && !w.menu.open) w.awake = false }
    readonly property bool chrome: awake || !video || !playing

    readonly property real listW: side && !pip ? Math.min(280, width * 0.4) : 0
    Item {
        id: stage
        width: parent.width - w.listW; height: parent.height
        VideoOutput { id: vo; anchors.fill: parent; visible: w.video; fillMode: VideoOutput.PreserveAspectFit }
        // music
        Item {
            visible: !w.video && !!w.item; anchors.fill: parent
            Image { id: glow; anchors.fill: parent; source: w.art; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(24, 24); smooth: true; opacity: Theme.dark ? 0.35 : 0.30; visible: w.art !== "" }
            Column {
                anchors.centerIn: parent; anchors.verticalCenterOffset: w.pip ? 0 : -46; spacing: 16
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: Math.max(60, Math.min(260, stage.height - 270)); height: width; radius: 16; color: Theme.fill; visible: stage.height > 330
                    Sym { anchors.centerIn: parent; text: "music_note"; size: parent.width * 0.4; color: Theme.text3; visible: w.art === "" }
                    Image { anchors.fill: parent; source: w.art; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(520, 520); layer.enabled: false } }
                Column { spacing: 4; Txt { width: stage.width - 60; horizontalAlignment: Text.AlignHCenter; text: w.name; font.pixelSize: 21; font.weight: Font.Bold; font.family: Theme.display } Txt { width: stage.width - 60; horizontalAlignment: Text.AlignHCenter; text: [w.artist, mp.metaData.stringValue(MediaMetaData.AlbumTitle)].filter(x => x).join(" — "); color: Theme.text2; font.pixelSize: 14 } }
            }
        }
        Column { visible: !w.item; anchors.centerIn: parent; spacing: 12; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "play_circle"; size: 64; color: Theme.text3 } Txt { text: "Open or drop music, videos or a folder"; color: Theme.text2 } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Open…"; primary: true; onClicked: w.openDialog() } }
        MouseArea {
            anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: w.chrome ? Qt.ArrowCursor : Qt.BlankCursor
            property point p; property bool mv
            onPressed: m => { p = Qt.point(m.x, m.y); mv = false; keys.forceActiveFocus(); }
            onPositionChanged: m => { w.poke(); if (pressed && !mv && !w.full && Math.hypot(m.x - p.x, m.y - p.y) > 6) { mv = true; w.startSystemMove(); } }
            onClicked: m => { if (m.button === Qt.RightButton) return w.more(); if (!mv && w.video) one.restart(); }
            onDoubleClicked: m => { one.stop(); if (m.button === Qt.LeftButton) w.pip ? w.setPip(false) : w.setFull(!w.full); }
            onWheel: e => { ao.volume = Math.max(0, Math.min(1, ao.volume + e.angleDelta.y / 2400)); w.osd("Volume " + Math.round(ao.volume * 100) + "%"); }
            Timer { id: one; interval: 230; onTriggered: w.toggle() }
        }
        // subtitles from a file
        readonly property string line: { if (!w.subsOn || !w.subs.length) return ""; const t = mp.position - w.subShift; let lo = 0, hi = w.subs.length - 1; while (lo < hi) { const m = (lo + hi + 1) >> 1; if (w.subs[m].a <= t) lo = m; else hi = m - 1; } const s = w.subs[lo]; return s && t >= s.a && t <= s.b ? s.t : ""; }
        Rectangle { visible: stage.line !== ""; anchors.horizontalCenter: parent.horizontalCenter; y: stage.height - height - (w.chrome && !w.pip ? 122 : 24); width: Math.min(sb.implicitWidth + 24, stage.width - 30); height: sb.implicitHeight + 10; radius: 8; color: Qt.rgba(0, 0, 0, 0.55); Behavior on y { NumberAnimation { duration: Theme.med } } Text { id: sb; anchors.centerIn: parent; width: Math.min(implicitWidth, stage.width - 54); text: stage.line; textFormat: Text.StyledText; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: "white"; font.family: Theme.font; font.pixelSize: Math.max(13, stage.height / 24); font.weight: Font.Medium } }
        Rectangle { x: 24; y: w.barH + 10; width: os_.implicitWidth + 28; height: 34; radius: 17; color: Qt.rgba(0, 0, 0, 0.6); opacity: ot.running ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Txt { id: os_; anchors.centerIn: parent; color: "white" } Timer { id: ot; interval: 1100 } }
        DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (!d.hasUrls) return; const u = d.urls.map(x => Sys.local(x.toString())); if (u.length === 1 && /\.(srt|vtt)$/i.test(u[0])) w.loadSub(u[0]); else w.add(u, true); d.accept(); } }
        // control panel
        Rectangle {
            id: bar
            visible: opacity > 0 && !!w.item; opacity: w.chrome ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.med } }
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - (w.pip ? 6 : 18)
            width: Math.min(parent.width - (w.pip ? 12 : 36), 600); height: w.pip ? 40 : 88; radius: 20
            readonly property bool dk: w.video || Theme.dark
            readonly property color ink: dk ? Qt.rgba(1, 1, 1, 0.94) : Theme.text
            color: w.video ? Qt.rgba(0.10, 0.10, 0.12, 0.78) : Theme.fill; border.width: 1; border.color: Qt.rgba(1, 1, 1, dk ? 0.14 : 0.4)
            HoverHandler { id: bh }
            component B: IconBtn { ink: bar.ink; fill: 1 }
            Row { visible: !w.pip; anchors.horizontalCenter: parent.horizontalCenter; y: 8; spacing: 8
                B { width: 36; height: 36; size: 26; icon: "skip_previous"; tip: "Previous"; enabled: w.list.length > 1; onClicked: w.prev() } B { width: 36; height: 36; size: 24; icon: "replay_10"; onClicked: w.seek(mp.position - 10000) } B { width: 40; height: 36; size: 34; icon: w.playing ? "pause" : "play_arrow"; onClicked: w.toggle() } B { width: 36; height: 36; size: 24; icon: "forward_10"; onClicked: w.seek(mp.position + 10000) } B { width: 36; height: 36; size: 26; icon: "skip_next"; tip: "Next"; enabled: w.list.length > 1; onClicked: w.next(false) } }
            Row { visible: !w.pip && bar.width > 420; x: 14; y: 12; spacing: 4; B { icon: ao.muted || ao.volume === 0 ? "volume_off" : ao.volume < 0.5 ? "volume_down" : "volume_up"; onClicked: ao.muted = !ao.muted } Slide { y: 4; width: 74; value: ao.muted ? 0 : ao.volume; onMoved: v => { ao.muted = false; ao.volume = v; } } }
            Row { visible: !w.pip; anchors.right: parent.right; anchors.rightMargin: 12; y: 12; spacing: 0; B { visible: bar.width > 420; icon: "picture_in_picture_alt"; tip: "Small window"; onClicked: w.setPip(true) } B { visible: bar.width > 480; icon: "queue_music"; tip: "Playlist"; onClicked: w.side = !w.side } B { id: mb; icon: "more_horiz"; onClicked: w.more(mb) } B { visible: w.video; icon: w.full ? "fullscreen_exit" : "fullscreen"; onClicked: w.setFull(!w.full) } }
            B { visible: w.pip; x: 6; y: 6; icon: w.playing ? "pause" : "play_arrow"; onClicked: w.toggle() }
            B { visible: w.pip; x: parent.width - 36; y: 6; icon: "pip_exit"; tip: "Back to normal"; onClicked: w.setPip(false) }
            Item {
                id: sk
                x: w.pip ? 42 : 16; y: w.pip ? 10 : 56; width: parent.width - 2 * x; height: 20
                property real pre: -1
                readonly property real f: mp.duration > 0 ? (pre >= 0 ? pre : mp.position / mp.duration) : 0
                Txt { visible: !w.pip; width: 48; height: 20; text: w.clock(sk.pre >= 0 ? sk.pre * mp.duration : mp.position); font.pixelSize: 11; font.features: ({ "tnum": 1 }); color: bar.ink; opacity: 0.8 } Txt { visible: !w.pip; anchors.right: parent.right; width: 48; height: 20; horizontalAlignment: Text.AlignRight; text: "−" + w.clock(mp.duration - mp.position); font.pixelSize: 11; font.features: ({ "tnum": 1 }); color: bar.ink; opacity: 0.8 }
                Item { id: tr; x: w.pip ? 0 : 52; width: parent.width - 2 * x; height: 20
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: sm.containsMouse ? 7 : 5; radius: 4; color: bar.dk ? Qt.rgba(1, 1, 1, 0.24) : Theme.fillPress; Behavior on height { NumberAnimation { duration: Theme.fast } } Rectangle { width: Math.max(height, parent.width * sk.f); height: parent.height; radius: 4; color: bar.dk ? "white" : Theme.accent } }
                    Rectangle { visible: sm.containsMouse && mp.duration > 0; x: Math.max(0, Math.min(tr.width - width, sm.mouseX - width / 2)); y: -26; width: ht.implicitWidth + 14; height: 22; radius: 6; color: Qt.rgba(0, 0, 0, 0.75); Txt { id: ht; anchors.centerIn: parent; color: "white"; font.pixelSize: 11; text: w.clock(Math.max(0, Math.min(1, sm.mouseX / tr.width)) * mp.duration) } }
                    MouseArea { id: sm; anchors { fill: parent; topMargin: -4; bottomMargin: -4 } hoverEnabled: true; function g(m) { return Math.max(0, Math.min(1, m.x / tr.width)); } onPressed: m => sk.pre = g(m); onPositionChanged: m => { if (pressed) sk.pre = g(m); } onReleased: { w.seek(sk.pre * mp.duration); sk.pre = -1; } } }
            }
        }
    }
    function more(b) {
        const tr = (l, cur, set) => l.map((t, i) => ({ text: [t.stringValue(MediaMetaData.Language), t.stringValue(MediaMetaData.Title)].filter(x => x).join(" — ") || `Track ${i + 1}`, checked: cur === i, action: () => set(i) }));
        const it = [{ text: "Open…", icon: "folder_open", shortcut: "⌃O", action: () => openDialog(false) }, { text: "Add to Playlist…", icon: "playlist_add", action: () => openDialog(true) }, { text: "Playlist", icon: "queue_music", shortcut: "⌃L", checked: side, action: () => side = !side }, { sep: true },
            { text: "Save This Frame", icon: "photo_camera", shortcut: "⇧S", hidden: !video, action: () => frame() }, { text: "Speed", icon: "speed", sub: [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 3].map(r => ({ text: r + "×", checked: mp.playbackRate === r, action: () => mp.playbackRate = r })) }, { text: "Repeat", icon: "repeat", sub: [["off", "Off"], ["all", "Everything"], ["one", "This one"]].map(r => ({ text: r[1], checked: repeat === r[0], action: () => repeat = r[0] })) }, { text: "Shuffle", icon: "shuffle", checked: shuffle, action: () => shuffle = !shuffle },
            { text: "Sound Track", icon: "graphic_eq", hidden: mp.audioTracks.length < 2, sub: tr(mp.audioTracks, mp.activeAudioTrack, i => mp.activeAudioTrack = i) },
            { text: "Subtitles", icon: "subtitles", hidden: !video, sub: [{ text: "Off", checked: mp.activeSubtitleTrack < 0 && !(subsOn && subs.length), action: () => { mp.activeSubtitleTrack = -1; subsOn = false; } }].concat(tr(mp.subtitleTracks, mp.activeSubtitleTrack, i => { subsOn = false; mp.activeSubtitleTrack = i; }), item ? bus.subtitleFiles(item.path).map(f => ({ text: Sys.baseName(f), checked: subsOn && subFile === f, action: () => { mp.activeSubtitleTrack = -1; loadSub(f); } })) : [], [{ sep: true }, { text: "Load from File…", action: () => picker.show({ mode: "open", globs: ["*.srt", "*.vtt"], dir: item ? Sys.dirName(item.path) : undefined, done: l => { mp.activeSubtitleTrack = -1; loadSub(l[0]); } }) }, { text: "Show 0.5 s earlier", enabled: subs.length > 0, action: () => { subShift -= 500; osd("Subtitles " + subShift / 1000 + " s"); } }, { text: "Show 0.5 s later", enabled: subs.length > 0, action: () => { subShift += 500; osd("Subtitles +" + subShift / 1000 + " s"); } }]) },
            { sep: true }, { text: "Small Window", icon: "picture_in_picture_alt", shortcut: "P", checked: pip, action: () => setPip(!pip) }, { text: "Full Screen", icon: "fullscreen", shortcut: "F", checked: full, action: () => setFull(!full) }, { text: "Show in Files", icon: "folder", enabled: !!item, action: () => Sys.reveal(item.path) }];
        b ? menu.popupAt(b, it) : menu.popup(it);
    }
    // playlist
    Rectangle {
        visible: w.listW > 0; x: parent.width - w.listW; width: w.listW; height: parent.height; color: Theme.dark ? Qt.rgba(0.12, 0.12, 0.14, 0.92) : Qt.rgba(0.96, 0.96, 0.97, 0.94)
        Rectangle { width: 1; height: parent.height; color: Theme.separator }
        Txt { x: 16; y: 13; text: `Playlist  ·  ${w.list.length}`; font.weight: Font.Bold }
        Row { anchors.right: parent.right; anchors.rightMargin: 8; y: 9; IconBtn { icon: "shuffle"; tip: "Shuffle"; ink: w.shuffle ? Theme.accent : Theme.text2; onClicked: w.shuffle = !w.shuffle } IconBtn { icon: w.repeat === "one" ? "repeat_one" : "repeat"; tip: "Repeat"; ink: w.repeat !== "off" ? Theme.accent : Theme.text2; onClicked: w.repeat = ({ off: "all", all: "one", one: "off" })[w.repeat] } IconBtn { icon: "save"; tip: "Save playlist"; enabled: w.list.length > 0; onClicked: w.picker.show({ mode: "save", name: "Playlist.m3u8", dir: Sys.folder("music"), done: l => bus.savePlaylist(l[0], w.list.map(x => x.path)) }) } IconBtn { icon: "add"; tip: "Add"; onClicked: w.openDialog(true) } }
        ListView {
            id: pl
            x: 8; y: 46; width: parent.width - 16; height: parent.height - y - 8; clip: true; model: w.list; boundsBehavior: Flickable.StopAtBounds; currentIndex: w.at
            delegate: Hover { id: r; required property var modelData; required property int index; width: pl.width; height: 34; active: index === w.at; activeColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                Txt { visible: r.index !== w.at; width: 28; height: 34; horizontalAlignment: Text.AlignRight; text: r.index + 1; font.pixelSize: 11; color: Theme.text3 } Sym { visible: r.index === w.at; x: 11; anchors.verticalCenter: parent.verticalCenter; text: w.playing ? "equalizer" : "pause"; size: 16; fill: 1; color: Theme.accent }
                Txt { x: 36; width: parent.width - 64; height: 34; text: r.modelData.name } IconBtn { visible: r.hovered || hovered; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } width: 22; height: 22; size: 14; icon: "close"; onClicked: { const l = w.list.slice(), i = r.index; l.splice(i, 1); if (i === w.at) { w.list = l; if (l.length) w.start(Math.min(i, l.length - 1)); else w.start(-1); } else { if (i < w.at) w.at--; w.list = l; } w.mix(); } }
                onClicked: w.start(index) }
        }
        ScrollBar { flick: pl }
    }
    lights: !pip && chrome
}
