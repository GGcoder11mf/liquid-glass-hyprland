import QtQuick
import Quickshell.Widgets
import qs.services
import qs.widgets

// Screen Time: today's total and hours; medium adds the apps used most.
Item {
    id: tb
    required property var w_
    readonly property bool live: w_.live
    readonly property bool wide: w_.size !== "s"
    readonly property var list: live ? ScreenTime.apps(ScreenTime.today) : [{ id: "rice.ripple", s: 5400, cat: 0 }, { id: "rice.player", s: 3100, cat: 1 }, { id: "rice.notes", s: 1500, cat: 2 }]
    readonly property var hr: live ? ScreenTime.hours(ScreenTime.today) : Array.from({ length: 24 }, (_, h) => [h > 8 && h < 21 ? 700 * (1 + Math.sin(h)) : 0, h > 17 && h < 22 ? 1300 : 0, h > 9 && h < 16 ? 900 : 0, 0, 0, 0])
    component T: Txt { color: Desk.ink; style: Desk.clear ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.22) }
    TapHandler { enabled: tb.live; onTapped: Shell.openSettings("screentime") }
    T { x: 14; y: 12; text: "Screen Time"; font.pixelSize: 12; font.weight: Font.Bold; color: Desk.ink2 }
    T { x: 14; y: 28; width: 136; text: ScreenTime.span(tb.list.reduce((a, x) => a + x.s, 0)); font.family: Theme.display; font.pixelSize: 24; font.weight: Font.DemiBold; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14 }
    StackBars {
        x: 14; y: 68; width: 132; height: parent.height - y - 10; base: 15; thick: 6; live: false; ink: Desk.ink2; most: 3600
        hues: ScreenTime.cats.map((c, i) => ScreenTime.hue(i, Desk.lightInk))
        bars: tb.hr.slice(6).map((p, i) => ({ parts: p, label: "" }))
        Rectangle { y: parent.height - 15; width: parent.width; height: 1; color: Desk.ink3 }
        Repeater { model: [6, 12, 18]; T { required property int modelData; x: (modelData - 6) * parent.width / 18; y: parent.height - 13; height: 13; text: Qt.formatTime(new Date(2020, 0, 1, modelData), Prefs.clock24h ? "HH" : "h ap"); font.pixelSize: 10; color: Desk.ink2 } }
    }
    Column {
        visible: tb.wide; x: 172; anchors.verticalCenter: parent.verticalCenter; spacing: 10; width: parent.width - 186
        Repeater {
            model: tb.wide ? tb.list.slice(0, 3) : []
            Item {
                required property var modelData
                width: parent.width; height: 34
                IconImage { implicitSize: 32; anchors.verticalCenter: parent.verticalCenter; source: Apps.icon(parent.modelData.id) }
                T { x: 42; y: 0; width: parent.width - 42; height: 17; text: Apps.name(parent.modelData.id); font.weight: Font.DemiBold }
                T { x: 42; y: 17; height: 15; text: ScreenTime.span(parent.modelData.s); font.pixelSize: 12; color: Desk.ink2 }
            }
        }
        T { visible: tb.list.length === 0; width: parent.width; wrapMode: Text.Wrap; text: Prefs.screenTime ? "Nothing counted yet" : "Turned off in Settings"; color: Desk.ink2 }
    }
}
