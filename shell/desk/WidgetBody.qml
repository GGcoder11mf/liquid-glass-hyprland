import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.UPower
import qs.services
import qs.widgets
import qs.clock

// What a widget shows (no glass of its own: used by the desktop, the drag ghost and the gallery).
Item {
    id: w
    property string uid: ""
    property string type: "clock"
    property string size: "s"
    property var cfg: ({})
    property bool live: true                 // false in the gallery: no typing, no sampling
    signal store(string key, var value)
    readonly property bool wide: size !== "s"

    Loader {
        anchors.fill: parent
        sourceComponent: ({ clock: cClock, digital: cDigital, world: cWorld, calendar: cCalendar, weather: cWeather, music: cMusic, system: cSystem,
            battery: cBattery, notes: cNotes, reminders: cReminders, photo: cPhoto })[w.type]
    }
    component WTxt: Txt { color: Desk.ink; style: Desk.clear ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.22) }
    component WSym: Sym { color: Desk.ink }
    component Title: WTxt { font.pixelSize: 12; font.weight: Font.Bold; color: Desk.ink2 }

    // ── analog clock ──
    component Hand: Item {
        id: hand
        property real len: 0.3
        property real thick: 0.04
        property color c: Desk.ink
        anchors.fill: parent
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * (0.5 - hand.len); width: Math.max(1.5, parent.width * hand.thick); height: parent.height * (hand.len + 0.04); radius: width / 2; color: hand.c; antialiasing: true }
    }
    component Dial: Item {
        id: dial
        property date t
        property bool seconds: false
        Rectangle { anchors.fill: parent; radius: width / 2; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.55) }
        Repeater {
            model: 12
            Item {
                required property int index
                anchors.fill: parent; rotation: index * 30
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: dial.width * 0.045; width: dial.width * 0.02; height: dial.width * (parent.index % 3 ? 0.05 : 0.09); radius: width / 2; color: parent.index % 3 ? Desk.ink2 : Desk.ink }
            }
        }
        Hand { len: 0.24; thick: 0.045; rotation: (dial.t.getHours() % 12) * 30 + dial.t.getMinutes() / 2 }
        Hand { len: 0.38; thick: 0.035; rotation: dial.t.getMinutes() * 6 }
        Hand { visible: dial.seconds; len: 0.40; thick: 0.012; c: Theme.orange; rotation: dial.t.getSeconds() * 6 }
        Rectangle { anchors.centerIn: parent; width: dial.width * 0.06; height: width; radius: width / 2; color: dial.seconds ? Theme.orange : Desk.ink }
    }
    Component {
        id: cClock
        Item {
            SystemClock { id: sc; precision: w.live && !Windows.fullscreen && !Shell.locked ? SystemClock.Seconds : SystemClock.Minutes }
            Dial { anchors.fill: parent; anchors.margins: 12; t: sc.date; seconds: w.live }
        }
    }
    // ── digital clock faces ──
    Component {
        id: cDigital
        Fit {
            readonly property bool ticks: w.cfg.secs === true && Clocks.info(face).secs === true
            SystemClock { id: dc; enabled: w.live; precision: parent.ticks && !Windows.fullscreen && !Shell.locked ? SystemClock.Seconds : SystemClock.Minutes }
            face: w.cfg.face ?? "classic"
            t: w.live ? Clocks.parts(dc.date) : Clocks.sample
            secs: ticks && w.live
            motion: w.live
            ink: Desk.ink; shadow: Desk.clear
            family: Prefs.clockFont; weight: Prefs.clockWeight
            margin: w.size === "s" ? 13 : 18
        }
    }
    Component {
        id: cWorld
        Row {
            id: wr
            SystemClock { id: wc; precision: SystemClock.Minutes }
            leftPadding: 14; topPadding: 20; spacing: 10
            Repeater {
                model: w.cfg.cities ?? [["London", "Europe/London"], ["New York", "America/New_York"], ["Tokyo", "Asia/Tokyo"], ["Sydney", "Australia/Sydney"]]
                Column {
                    id: city
                    required property var modelData
                    property int off: 0              // minutes from UTC, from the system's time zone data
                    spacing: 5
                    readonly property date local: new Date(wc.date.getTime() + (off + wc.date.getTimezoneOffset()) * 60000)
                    CommandOnce { command: ["env", "TZ=" + city.modelData[1], "date", "+%z"]; onOut: t => city.off = (t[0] === "-" ? -1 : 1) * (Number(t.slice(1, 3)) * 60 + Number(t.slice(3, 5))) }
                    Dial { width: 70; height: 70; t: city.local }
                    WTxt { width: 70; horizontalAlignment: Text.AlignHCenter; text: city.modelData[0]; font.pixelSize: 11; font.weight: Font.DemiBold }
                    WTxt { width: 70; horizontalAlignment: Text.AlignHCenter; text: Qt.formatTime(city.local, Prefs.clock24h ? "HH:mm" : "h:mm AP"); font.pixelSize: 11; color: Desk.ink2 }
                }
            }
        }
    }
    // ── calendar ──
    Component {
        id: cCalendar
        Item {
            MiniCalendar { id: mc; ink: Desk.ink; ink2: Desk.ink2; ink3: Desk.ink3; x: w.wide ? 186 : 11; y: 9; cell: 19.6; height: implicitHeight; width: implicitWidth }
            Column {
                visible: w.wide
                x: 16; y: 14
                WTxt { text: Qt.formatDate(mc.today, "dddd").toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; color: Desk.clear ? Desk.ink : Theme.red }
                WTxt { text: mc.today.getDate(); font.family: Theme.display; font.pixelSize: 52; font.weight: Font.Medium }
                WTxt { text: Qt.formatDate(mc.today, "MMMM yyyy"); color: Desk.ink2 }
            }
        }
    }
    // ── weather ──
    Component {
        id: cWeather
        Item {
            Column {
                x: 16; y: 13
                WTxt { width: w.wide ? 170 : 128; text: Weather.location || "Weather"; font.weight: Font.DemiBold; font.pixelSize: 14 }
                WTxt { text: Weather.temp + "°"; font.family: Theme.display; font.pixelSize: 40; font.weight: Font.Light }
            }
            WSym { x: w.wide ? parent.width - 40 : 16; y: w.wide ? 14 : 84; text: Weather.currentIcon; size: 24; fill: 1; color: ["sunny", "partly_cloudy_day"].includes(Weather.currentIcon) ? "#ffd426" : Desk.ink }
            WTxt { visible: w.wide; anchors.right: parent.right; anchors.rightMargin: 16; y: 42; text: Weather.desc; font.pixelSize: 12; font.weight: Font.Medium; width: 150; horizontalAlignment: Text.AlignRight }
            WTxt { visible: w.wide; anchors.right: parent.right; anchors.rightMargin: 16; y: 58; text: "H:" + Weather.high + "°  L:" + Weather.low + "°"; font.pixelSize: 12; color: Desk.ink2 }
            Column {
                visible: !w.wide
                x: 16; y: 110
                WTxt { width: 130; text: Weather.desc; font.pixelSize: 12; font.weight: Font.Medium }
                WTxt { text: "H:" + Weather.high + "°  L:" + Weather.low + "°"; font.pixelSize: 12; color: Desk.ink2 }
            }
            Row {
                visible: w.wide
                x: 16; y: 86; width: parent.width - 32
                Repeater {
                    model: { const h = new Date().getHours(), l = Weather.hourly, i = l.findIndex(x => Number(x.time.slice(0, 2)) + 3 > h); return [...l.slice(Math.max(0, i)), ...l.slice(0, Math.max(0, i))].slice(0, 6); }
                    Column {
                        required property var modelData
                        required property int index
                        readonly property int hh: Number(modelData.time.slice(0, 2))
                        width: (w.width - 32) / 6; spacing: 3
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.index === 0 ? "Now" : Prefs.clock24h ? parent.modelData.time.slice(0, 2) : (parent.hh % 12 || 12) + (parent.hh < 12 ? " AM" : " PM"); font.pixelSize: 11; color: Desk.ink2; font.weight: Font.DemiBold }
                        WSym { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.icon(parent.modelData.code, parent.hh < 6 || parent.hh >= 20); size: 18; fill: 1; color: text === "sunny" || text === "partly_cloudy_day" ? "#ffd426" : Desk.ink }
                        WTxt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.temp + "°"; font.weight: Font.DemiBold; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
    // ── music ──
    Component {
        id: cMusic
        Item { NowPlaying { ink: Desk.ink; ink2: Desk.ink2; ink3: Desk.ink3; inkFill: Desk.clear ? Qt.rgba(1, 1, 1, 0.2) : Theme.fill; x: 16; y: 14; width: parent.width - 32; height: parent.height - 28 } }
    }
    // ── system rings ──
    component Ring: Item {
        id: ring
        property real value: 0
        property color c: Theme.accent
        property string sym: ""
        property string label: ""
        property real line: 7
        property real shown: value
        Behavior on shown { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
        onShownChanged: cv.requestPaint()
        onCChanged: cv.requestPaint()
        Canvas {
            id: cv
            anchors.fill: parent
            onPaint: {
                const g = getContext("2d"), r = width / 2 - ring.line / 2;
                g.reset(); g.lineWidth = ring.line; g.lineCap = "round";
                g.strokeStyle = Qt.rgba(ring.c.r, ring.c.g, ring.c.b, 0.24); g.beginPath(); g.arc(width / 2, height / 2, r, 0, 2 * Math.PI); g.stroke();
                if (ring.shown > 0.005) { g.strokeStyle = ring.c; g.beginPath(); g.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, ring.shown)); g.stroke(); }
            }
        }
        WSym { anchors.centerIn: parent; text: ring.sym; size: Math.round(ring.width * 0.36); fill: 1 }
    }
    Component {
        id: cSystem
        Item {
            Component.onCompleted: if (w.live) Stats.users++
            Component.onDestruction: if (w.live) Stats.users--
            readonly property var rows: [
                { v: w.live ? Stats.cpu : 0.3, c: Theme.green, s: "memory", n: "CPU", t: Math.round(Stats.cpu * 100) + "%" },
                { v: w.live ? Stats.mem : 0.5, c: Theme.orange, s: "memory_alt", n: "Memory", t: Stats.memText },
                { v: w.live ? Stats.disk : 0.2, c: "#0a84ff", s: "hard_drive", n: "Disk", t: Stats.diskText },
                { v: w.live ? Math.min(1, Stats.temp / 95) : 0.45, c: Theme.red, s: "device_thermostat", n: "CPU Temp", t: Stats.temp ? Stats.temp + "°" : "–" }]
            Grid {
                anchors.centerIn: parent
                columns: w.wide ? 4 : 2; spacing: w.wide ? 14 : 10
                Repeater {
                    model: 4
                    Column {
                        required property int index
                        readonly property var d: parent.parent.rows[index]
                        spacing: 4
                        Ring { width: w.wide ? 64 : 62; height: width; value: parent.d.v; c: parent.d.c; sym: parent.d.s; anchors.horizontalCenter: parent.horizontalCenter }
                        WTxt { visible: w.wide; width: 66; horizontalAlignment: Text.AlignHCenter; text: parent.d.n; font.pixelSize: 11; font.weight: Font.DemiBold }
                        WTxt { visible: w.wide; width: 66; horizontalAlignment: Text.AlignHCenter; text: parent.d.t; font.pixelSize: 11; color: Desk.ink2 }
                    }
                }
            }
        }
    }
    // ── batteries: this computer (if it has one) + Bluetooth devices ──
    Component {
        id: cBattery
        Item {
            readonly property var devs: {
                const out = [];
                if (UPower.displayDevice?.isLaptopBattery) out.push({ n: "Computer", v: UPower.displayDevice.percentage, s: "laptop_mac" });
                for (const d of Bt.connected) out.push({ n: d.name, v: d.batteryAvailable ? d.battery : -1, s: Bt.icon(d) });
                return out.slice(0, w.wide ? 4 : 4);
            }
            WTxt { visible: parent.devs.length === 0; anchors.centerIn: parent; width: parent.width - 30; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "No devices connected"; color: Desk.ink2 }
            Grid {
                anchors.centerIn: parent
                columns: w.wide ? 4 : 2; spacing: w.wide ? 14 : 10
                Repeater {
                    model: parent.parent.devs
                    Column {
                        required property var modelData
                        spacing: 4
                        Ring { width: w.wide ? 64 : 62; height: width; value: Math.max(0, parent.modelData.v); c: parent.modelData.v >= 0 && parent.modelData.v < 0.2 ? Theme.red : Theme.green; sym: parent.modelData.s }
                        WTxt { visible: w.wide; width: 64; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.v < 0 ? "–" : Math.round(parent.modelData.v * 100) + "%"; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
    // ── notes ──
    Component {
        id: cNotes
        Item {
            Row { x: 14; y: 11; spacing: 5; WSym { text: "sticky_note_2"; size: 15; fill: 1; color: Theme.yellow } Title { text: "Notes"; color: Desk.clear ? Desk.ink : Theme.yellow } }
            Flickable {
                id: noteFlick
                x: 14; y: 32; width: parent.width - 28; height: parent.height - 42
                contentHeight: te.implicitHeight; clip: true
                TextEdit {
                    id: te
                    width: parent.width
                    height: Math.max(implicitHeight, noteFlick.height)      // a click anywhere on the note starts writing
                    enabled: w.live
                    wrapMode: TextEdit.Wrap
                    color: Desk.ink; font.family: Theme.font; font.pixelSize: 13
                    selectByMouse: true; selectionColor: Theme.accent
                    Component.onCompleted: text = w.cfg.text ?? ""
                    onTextChanged: if (w.live) saveNote.restart()
                    Keys.onEscapePressed: focus = false
                    Timer { id: saveNote; interval: 600; onTriggered: if (te.text !== (w.cfg.text ?? "")) w.store("text", te.text) }
                    Component.onDestruction: if (saveNote.running && w.live) w.store("text", text)
                    WTxt { visible: te.text === ""; text: "Click to write…"; color: Desk.ink3 }
                }
            }
        }
    }
    // ── reminders ──
    Component {
        id: cReminders
        Item {
            id: rem
            readonly property var items: w.cfg?.items ?? (w.live ? [] : ["Buy milk", "Call home", "Water plants"])
            Row { x: 14; y: 11; spacing: 5; WSym { text: "checklist"; size: 15; color: Theme.orange } Title { text: "Reminders"; color: Desk.clear ? Desk.ink : Theme.orange } }
            WTxt { anchors.right: parent.right; anchors.rightMargin: 14; y: 8; text: rem.items?.length ?? 0; font.pixelSize: 18; font.weight: Font.Bold }
            Flickable {
                x: 12; y: 34; width: parent.width - 24; height: parent.height - 66; clip: true
                contentHeight: rc.implicitHeight
                Column {
                    id: rc
                    width: parent.width
                    Repeater {
                        model: rem.items
                        Item {
                            required property string modelData
                            required property int index
                            width: rc.width; height: 24
                            Rectangle { id: tick; y: 5; width: 14; height: 14; radius: 7; color: tm.containsMouse ? Theme.orange : "transparent"; border.width: 1.4; border.color: tm.containsMouse ? Theme.orange : Desk.ink2 }
                            WTxt { x: 21; width: parent.width - 21; height: parent.height; text: parent.modelData }
                            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; enabled: w.live; cursorShape: Qt.PointingHandCursor; onClicked: { const a = [...rem.items]; a.splice(parent.index, 1); w.store("items", a); } }
                        }
                    }
                }
            }
            TextInput {
                x: 14; width: parent.width - 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                enabled: w.live; clip: true
                color: Desk.ink; font.family: Theme.font; font.pixelSize: 13
                onAccepted: { if (text.trim()) w.store("items", [...rem.items, text.trim()]); text = ""; }
                Keys.onEscapePressed: focus = false
                WTxt { visible: parent.text === "" && !parent.activeFocus; text: "+ New Reminder"; color: Desk.ink2 }
            }
        }
    }
    // ── photo ──
    Component {
        id: cPhoto
        ClippingRectangle {
            id: photo
            readonly property var pool: Wall.list
            radius: 26; color: "transparent"
            Image {
                anchors.fill: parent
                source: photo.pool.length ? "file://" + photo.pool[((w.cfg.n ?? 0) + new Date().getDate()) % photo.pool.length] : ""
                sourceSize: Qt.size(680, 680); fillMode: Image.PreserveAspectCrop; asynchronous: true
            }
            WTxt { visible: photo.pool.length === 0; anchors.centerIn: parent; text: "Put pictures in ~/Pictures"; font.pixelSize: 11; color: Desk.ink2 }
        }
    }
}
