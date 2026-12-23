import QtQuick
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    property string open: ""
    Group {
        title: "Focus"
        footer: "While a Focus is on, banners stay away and wait in Notification Centre. Alarms always come through."
        Repeater {
            model: Focus.modes.map(m => m.id)
            Column {
                id: fm
                required property string modelData
                required property int index
                readonly property var m: Focus.get(modelData) ?? ({ allow: [], days: [] })
                readonly property bool shown: pane.open === modelData
                readonly property bool own: modelData.startsWith("f")
                width: parent.width
                SRow {
                    line: fm.index > 0; label: fm.m.name ?? ""; sub: Prefs.focus === fm.modelData ? Focus.sub : Focus.plan(fm.m); icon: fm.m.icon ?? ""; iconColor: fm.m.color ?? "gray"
                    Row { spacing: 10; Toggle { anchors.verticalCenter: parent.verticalCenter; checked: Prefs.focus === fm.modelData; onToggled: v => Focus.set(v ? fm.modelData : "", 0, "me") } SButton { text: fm.shown ? "Done" : "Options…"; onClicked: pane.open = fm.shown ? "" : fm.modelData } }
                }
                Loader {
                    width: parent.width; active: fm.shown; visible: active; height: active ? implicitHeight : 0
                    sourceComponent: Column {
                        function time(t: string): int { const x = t.trim().toLowerCase().match(/^(\d{1,2})(?:[:.](\d\d))?\s*([ap])?m?$/); if (!x) return -1; let h = +x[1]; if (x[3] === "p" && h < 12) h += 12; if (x[3] === "a" && h === 12) h = 0; const n = +(x[2] ?? 0); return h < 24 && n < 60 ? h * 60 + n : -1; }
                        id: ed
                        SRow { visible: fm.own; label: "Name"; SField { value: fm.m.name; onEdited: t => { if (t.trim()) Focus.edit(fm.modelData, { name: t.trim() }); } } }
                        SToggle { label: "By schedule"; checked: fm.m.on; onToggled: v => Focus.edit(fm.modelData, { on: v }) }
                        SRow {
                            visible: fm.m.on; label: "Days"
                            Row {
                                spacing: 6
                                Repeater {
                                    model: [1, 2, 3, 4, 5, 6, 7]
                                    Item {
                                        id: dy
                                        required property int modelData
                                        readonly property bool on: fm.m.days.includes(modelData)
                                        width: 26; height: 26
                                        ControlGlass { knobR_: Qt.rect(0, 0, 26, 26); color: dy.on ? Theme.accent : Theme.fill; rim: Theme.dark ? 0.8 : 0.3 }
                                        Txt { anchors.centerIn: parent; text: "MTWTFSS"[dy.modelData - 1]; font.pixelSize: 11; font.weight: Font.DemiBold; color: dy.on ? Theme.accentInk : Theme.text }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Focus.edit(fm.modelData, { days: dy.on ? fm.m.days.filter(d => d !== dy.modelData) : fm.m.days.concat([dy.modelData]).sort() }) }
                                    }
                                }
                            }
                        }
                        SRow {
                            visible: fm.m.on; label: "Time"; sub: fm.m.to <= fm.m.from ? "Ends the next day" : ""
                            Row {
                                spacing: 8
                                SField { width: 88; value: Focus.mins(fm.m.from); onEdited: t => { const n = ed.time(t); if (n >= 0) Focus.edit(fm.modelData, { from: n }); input.text = Focus.mins(fm.m.from); } }
                                Txt { anchors.verticalCenter: parent.verticalCenter; text: "to"; color: Theme.text2 }
                                SField { width: 88; value: Focus.mins(fm.m.to); onEdited: t => { const n = ed.time(t); if (n >= 0) Focus.edit(fm.modelData, { to: n }); input.text = Focus.mins(fm.m.to); } }
                            }
                        }
                        SToggle { label: "While an app is full screen"; sub: "Games and films"; checked: fm.m.full; onToggled: v => Focus.edit(fm.modelData, { full: v }) }
                        SToggle { label: "Dark appearance"; checked: fm.m.dark; onToggled: v => Focus.edit(fm.modelData, { dark: v }) }
                        SToggle { label: "Night Shift"; checked: fm.m.warm; onToggled: v => Focus.edit(fm.modelData, { warm: v }) }
                        Repeater {
                            model: fm.m.allow
                            SRow { id: al; required property string modelData; readonly property var e: Apps.every.find(x => x.id === modelData) ?? null; label: e ? Apps.label(e) : modelData; sub: "Allowed"; image: e ? Apps.icon(e.id) : ""; icon: e ? "" : "apps"; iconColor: "#8e8e93"; SButton { text: "Remove"; onClicked: Focus.edit(fm.modelData, { allow: fm.m.allow.filter(a => a !== al.modelData) }) } }
                        }
                        SPick { label: "Let an app through"; current: "Add…"; options: Prefs.notifApps.filter(n => !Apps.every.some(e => e.name === n || Apps.label(e) === n)).map(n => ({ value: n, label: n, sub: "has sent notifications" })).concat(Apps.every.map(e => ({ value: e.id, label: Apps.label(e), sub: "" }))).filter(o => !fm.m.allow.includes(o.value)); onPicked: v => Focus.edit(fm.modelData, { allow: fm.m.allow.concat([v]) }) }
                        SRow { visible: fm.own; label: ""; SButton { text: "Delete Focus"; onClicked: { pane.open = ""; Focus.remove(fm.modelData); } } }
                    }
                }
            }
        }
        SRow { label: "New Focus"; Row { spacing: 8; SField { id: nn; width: 150; placeholder: "Reading, Gaming…" } SButton { text: "Add"; enabled: nn.input.text.trim() !== ""; onClicked: { pane.open = Focus.add(nn.input.text); nn.input.text = ""; } } } }
    }
}
