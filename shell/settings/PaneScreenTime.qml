import QtQuick
import Quickshell.Widgets
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    property int ago: 0                       // 0 today … 6
    property bool all: false
    property string limiting: ""
    readonly property string key: ScreenTime.back(ago)
    readonly property var list: ScreenTime.apps(key)
    readonly property var cat: ScreenTime.byCat(list)
    readonly property real sum: list.reduce((a, x) => a + x.s, 0)
    readonly property var hues: ScreenTime.cats.map((c, i) => ScreenTime.hue(i, Theme.dark))
    readonly property var week: [6, 5, 4, 3, 2, 1, 0].map(n => { const k = ScreenTime.back(n), p = ScreenTime.byCat(ScreenTime.apps(k)); return { n: n, k: k, parts: p, sum: p.reduce((a, b) => a + b, 0) }; })
    readonly property var kept: week.filter(d => d.sum > 0)
    readonly property real mean: kept.length ? kept.reduce((a, d) => a + d.sum, 0) / kept.length : 0
    readonly property var steps: [15, 30, 45, 60, 90, 120, 180, 240, 300, 360, 480]
    function date(n: int): var { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate() - n, 12); }
    function dayName(n: int): string { return n === 0 ? "Today" : n === 1 ? "Yesterday" : Qt.formatDate(date(n), "dddd"); }
    function tell(parts: var, head: string): string { return [head].concat(parts.map((v, i) => ({ v: v, i: i })).filter(p => p.v >= 1).sort((a, b) => b.v - a.v).map(p => ScreenTime.cats[p.i] + "  " + ScreenTime.span(p.v))).join("\n"); }
    function time(t: string): int { const x = t.trim().toLowerCase().match(/^(\d{1,2})(?:[:.](\d\d))?\s*([ap])?m?$/); if (!x) return -1; let h = +x[1]; if (x[3] === "p" && h < 12) h += 12; if (x[3] === "a" && h === 12) h = 0; const m = +(x[2] ?? 0); return h < 24 && m < 60 ? h * 60 + m : -1; }
    function setDown(o: var): void { Prefs.stDown = Object.assign({}, Prefs.stDown, o); }

    Group {
        SToggle { label: "Screen Time"; sub: "Counts how long each app is in front. Stays on this computer, for five weeks."; icon: "hourglass_top"; iconColor: "#5e5ce6"; key: "screenTime" }
    }
    Group {
        visible: Prefs.screenTime || pane.kept.length > 0
        Item {
            width: parent.width; height: 66
            Txt { x: 16; y: 12; text: pane.dayName(pane.ago) + ", " + Qt.formatDate(pane.date(pane.ago), "d MMMM"); color: Theme.text2; font.pixelSize: Theme.textSm }
            Txt { x: 16; y: 28; text: ScreenTime.span(pane.sum); font.family: Theme.display; font.pixelSize: 28; font.weight: Font.DemiBold }
            Txt { anchors.right: parent.right; anchors.rightMargin: 16; y: 41; visible: pane.kept.length > 1; text: "Daily average " + ScreenTime.span(pane.mean); color: Theme.text2 }
        }
        Item {
            width: parent.width; height: 142
            readonly property real most: Math.max(3600, ...pane.week.map(d => d.sum)) * 1.04
            id: wk
            Rectangle { x: 16; width: parent.width - 32; y: 6 + 126 - 18; height: 1; color: Theme.separator }
            StackBars {
                x: 16; y: 6; width: parent.width - 32; height: 126; base: 18; thick: 24; hues: pane.hues; most: wk.most; picked: 6 - pane.ago; z: 2
                bars: pane.week.map(d => ({ parts: d.parts, label: Qt.formatDate(pane.date(d.n), "ddd"), tip: d.sum ? pane.tell(d.parts, ScreenTime.span(d.sum)) : "" }))
                onHit: i => pane.ago = 6 - i
            }
            Row { visible: pane.kept.length > 1; x: 16; y: 6 + 108 * (1 - pane.mean / wk.most); spacing: 4; Repeater { model: Math.max(0, Math.floor((wk.width - 32) / 10)); Rectangle { width: 6; height: 1.5; color: Theme.text2; opacity: 0.7 } } }
        }
        Item {
            width: parent.width; height: 112
            readonly property var hr: ScreenTime.hours(pane.key)
            id: hb
            Rectangle { x: 10; width: parent.width - 20; height: 1; color: Theme.separator }
            Repeater { model: 3; Item { required property int index; x: 16; y: 14 + index * 34; width: hb.width - 32; Rectangle { width: parent.width - 48; height: 1; color: Theme.separator; opacity: index === 2 ? 1 : 0.6 } Txt { anchors.right: parent.right; y: -7; height: 14; text: ["60 min", "30", "0"][index]; font.pixelSize: 10; color: Theme.text2 } } }
            StackBars {
                x: 16; y: 14; width: parent.width - 80; height: 86; base: 18; thick: 12; hues: pane.hues; most: 3600; z: 2
                bars: hb.hr.map((p, h) => { const s = p.reduce((a, b) => a + b, 0); return { parts: p, label: h % 6 === 0 ? Qt.formatTime(new Date(2020, 0, 1, h), Prefs.clock24h ? "HH" : "h ap") : "", tip: s >= 1 ? pane.tell(p, Qt.formatTime(new Date(2020, 0, 1, h), Prefs.clock24h ? "HH:00" : "h ap") + "  " + ScreenTime.span(s)) : "" }; })
            }
        }
        Flow {
            x: 16; width: parent.width - 32; topPadding: 8; bottomPadding: 12; spacing: 16
            Repeater {
                model: pane.cat.map((v, i) => ({ v: v, i: i })).filter(c => c.v >= 1)
                Row { required property var modelData; spacing: 6; Rectangle { width: 9; height: 9; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: pane.hues[parent.modelData.i] } Txt { text: ScreenTime.cats[parent.modelData.i]; font.pixelSize: Theme.textSm } Txt { text: ScreenTime.span(parent.modelData.v); font.pixelSize: Theme.textSm; color: Theme.text2 } }
            }
            Txt { visible: pane.sum < 1; text: "Nothing counted on this day"; color: Theme.text2 }
        }
    }
    Group {
        visible: pane.list.length > 0
        title: "Most Used"
        Repeater {
            model: (pane.all ? pane.list : pane.list.slice(0, 6)).map(x => x.id)
            Column {
                id: ap
                required property string modelData
                required property int index
                readonly property var a: pane.list.find(x => x.id === modelData) ?? ({ s: 0, cat: 5 })
                readonly property var lim: Prefs.stLimits.find(l => l.key === modelData) ?? null
                width: parent.width
                Item {
                    width: parent.width; height: 46
                    Rectangle { visible: ap.index > 0; x: 10; width: parent.width - 20; height: 1; color: Theme.separator }
                    IconImage { x: 12; anchors.verticalCenter: parent.verticalCenter; implicitSize: 28; source: Apps.icon(ap.modelData) }
                    Txt { x: 50; y: 6; width: 200; text: Apps.name(ap.modelData) }
                    Rectangle { x: 50; y: 28; width: Math.max(4, (parent.width - 50 - 180) * ap.a.s / Math.max(1, pane.list[0]?.s ?? 1)); height: 6; radius: 3; color: pane.hues[ap.a.cat]; Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
                    Txt { anchors.right: lb.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: ScreenTime.span(ap.a.s); color: Theme.text2; font.features: { "tnum": 1 } }
                    SButton { id: lb; visible: !ScreenTime.always.includes(ap.modelData); width: visible ? implicitWidth : 0; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: ap.lim ? ScreenTime.span(ap.lim.min * 60) : "Limit"; onClicked: pane.limiting = pane.limiting === ap.modelData ? "" : ap.modelData }
                }
                Flow {
                    visible: pane.limiting === ap.modelData; x: 50; width: parent.width - 60; spacing: 6; bottomPadding: 10
                    Repeater { model: [15, 30, 60, 120, 180, 240]; SButton { required property int modelData; text: ScreenTime.span(modelData * 60); primary: ap.lim?.min === modelData; onClicked: { ScreenTime.setLimit(ap.modelData, modelData); pane.limiting = ""; } } }
                    SButton { visible: ap.lim !== null; text: "No Limit"; onClicked: { ScreenTime.setLimit(ap.modelData, 0); pane.limiting = ""; } }
                }
            }
        }
        SRow { visible: pane.list.length > 6; label: ""; SButton { text: pane.all ? "Show Less" : "Show All " + pane.list.length; onClicked: pane.all = !pane.all } }
    }
    Group {
        readonly property var d: { ScreenTime.rev; return ScreenTime.days[pane.key] ?? null; }
        readonly property var notes: Object.entries(d?.notes ?? {}).sort((a, b) => b[1] - a[1])
        id: more
        visible: d !== null
        SRow { label: "Unlocked"; icon: "lock_open"; iconColor: "#8e8e93"; Txt { text: more.d?.unlocks === 1 ? "once" : (more.d?.unlocks ?? 0) + " times"; color: Theme.text2 } }
        SRow { label: "Notifications"; sub: more.notes.slice(0, 3).map(n => n[0] + " " + n[1]).join(" · "); icon: "notifications"; iconColor: "#ff3b30"; Txt { text: String(more.notes.reduce((a, n) => a + n[1], 0)); color: Theme.text2 } }
    }
    Group {
        visible: Prefs.screenTime
        title: "Limits"
        footer: "Five minutes before the end the island tells you. Then a panel comes in front of the app; you can still take more time."
        Repeater {
            model: Prefs.stLimits.map(l => l.key)
            SRow {
                id: li
                required property string modelData
                readonly property int min: Prefs.stLimits.find(l => l.key === modelData)?.min ?? 60
                readonly property bool group: modelData.startsWith("cat:")
                label: ScreenTime.keyName(modelData); sub: ScreenTime.span(ScreenTime.used(modelData)) + " of " + ScreenTime.span(min * 60) + " today"
                icon: group ? ["language", "movie", "work", "sports_esports", "forum", "category"][ScreenTime.cats.indexOf(modelData.slice(4))] : ""; iconColor: group ? pane.hues[ScreenTime.cats.indexOf(modelData.slice(4))] : "gray"; image: group ? "" : Apps.icon(modelData)
                Row {
                    spacing: 6
                    SButton { text: "−"; onClicked: ScreenTime.setLimit(li.modelData, pane.steps.slice().reverse().find(s => s < li.min) ?? 15) }
                    Txt { width: 84; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: ScreenTime.span(li.min * 60) }
                    SButton { text: "+"; onClicked: ScreenTime.setLimit(li.modelData, pane.steps.find(s => s > li.min) ?? 480) }
                    SButton { text: "Remove"; onClicked: ScreenTime.setLimit(li.modelData, 0) }
                }
            }
        }
        SPick {
            label: "New limit"; current: "Add…"
            options: ScreenTime.cats.slice(0, 5).map(c => ({ value: "cat:" + c, label: "All " + c, sub: "every app of this kind" })).concat(Apps.list.filter(e => !ScreenTime.always.includes(e.id)).map(e => ({ value: e.id, label: Apps.label(e), sub: ScreenTime.cats[ScreenTime.cat(e.id)] }))).filter(o => !Prefs.stLimits.some(l => l.key === o.value))
            onPicked: v => ScreenTime.setLimit(v, 60)
        }
    }
    Group {
        visible: Prefs.screenTime
        title: "Downtime"
        footer: "Only the apps you allow open without asking. Settings, Terminal, Clock and Calculator always do."
        SToggle { label: "By schedule"; icon: "bedtime"; iconColor: "#5e5ce6"; checked: Prefs.stDown.on; onToggled: v => pane.setDown({ on: v }) }
        SRow {
            visible: Prefs.stDown.on; label: "Days"
            Row {
                spacing: 6
                Repeater {
                    model: [1, 2, 3, 4, 5, 6, 7]
                    Item {
                        id: dy
                        required property int modelData
                        readonly property bool on: Prefs.stDown.days.includes(modelData)
                        width: 26; height: 26
                        ControlGlass { knobR_: Qt.rect(0, 0, 26, 26); color: dy.on ? Theme.accent : Theme.fill; rim: Theme.dark ? 0.8 : 0.3 }
                        Txt { anchors.centerIn: parent; text: "MTWTFSS"[dy.modelData - 1]; font.pixelSize: 11; font.weight: Font.DemiBold; color: dy.on ? Theme.accentInk : Theme.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pane.setDown({ days: dy.on ? Prefs.stDown.days.filter(d => d !== dy.modelData) : Prefs.stDown.days.concat([dy.modelData]) }) }
                    }
                }
            }
        }
        SRow {
            visible: Prefs.stDown.on; label: "Time"; sub: Prefs.stDown.to <= Prefs.stDown.from ? "Ends the next day" : ""
            Row {
                spacing: 8
                SField { width: 88; value: Focus.mins(Prefs.stDown.from); onEdited: t => { const n = pane.time(t); if (n >= 0) pane.setDown({ from: n }); input.text = Focus.mins(Prefs.stDown.from); } }
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "to"; color: Theme.text2 }
                SField { width: 88; value: Focus.mins(Prefs.stDown.to); onEdited: t => { const n = pane.time(t); if (n >= 0) pane.setDown({ to: n }); input.text = Focus.mins(Prefs.stDown.to); } }
            }
        }
        Repeater {
            model: Prefs.stDown.on ? Prefs.stDown.allow : []
            SRow { id: al; required property string modelData; label: Apps.name(modelData); sub: "Allowed"; image: Apps.icon(modelData); SButton { text: "Remove"; onClicked: pane.setDown({ allow: Prefs.stDown.allow.filter(x => x !== al.modelData) }) } }
        }
        SPick { visible: Prefs.stDown.on; label: "Allow an app"; current: "Add…"; options: Apps.list.filter(e => !Prefs.stDown.allow.includes(e.id) && !ScreenTime.always.includes(e.id)).map(e => ({ value: e.id, label: Apps.label(e), sub: ScreenTime.cats[ScreenTime.cat(e.id)] })); onPicked: v => pane.setDown({ allow: Prefs.stDown.allow.concat([v]) }) }
    }
    Group {
        visible: pane.kept.length > 0
        SRow { id: del; property bool sure: false; label: del.sure ? "Delete all recorded times?" : "Recorded times"; Row { spacing: 8; SButton { visible: del.sure; text: "Cancel"; onClicked: del.sure = false } SButton { text: "Delete"; primary: del.sure; onClicked: { if (del.sure) { ScreenTime.clear(); pane.ago = 0; } del.sure = !del.sure; } } } }
    }
}
