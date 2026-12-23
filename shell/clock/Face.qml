import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.services

// Draws one clock face as a plain shape in `ink`. Whoever shows it turns that shape into glass (DepthClock),
// or uses it as it is (widgets, previews). Everything is sized from `em`, the height of a normal clock's type.
Item {
    id: me
    property string face: "classic"
    property var t: Clocks.sample
    property real em: 236
    property real areaW: 1920                 // space for faces that span the screen
    property real areaH: 1080
    property string family: "Inter Display"
    property int weight: 650
    property real sx: 1
    property real sy: 1
    property bool secs: false
    property real align: 0.5                  // where shorter lines sit
    property bool motion: true                // digits glide to their next value
    property color ink: "white"
    property real ss: 3                       // supersampling of inner layers
    readonly property real sk: weight / 650
    readonly property real stem: ld.item?.stem ?? em * 0.155 * sk       // typical stroke width: sets how thick the glass looks
    implicitWidth: ld.item ? ld.item.implicitWidth : 1
    implicitHeight: ld.item ? ld.item.implicitHeight : 1
    Loader {
        id: ld
        width: me.implicitWidth; height: me.implicitHeight
        sourceComponent: ({ classic: classic, banner: banner, serif: serif, duo: duo, roman: roman, tall: tall, tower: tower, stack: stack, strip: strip, sideways: sideways, stairs: stairs,
            wide: wide, horizon: horizon, thread: thread, timeline: timeline, corners: corners, flip: flip, roll: roll, seven: seven, dots: dots, type: type, liquid: liquid,
            outline: outline, neon: neon, beads: beads, blinds: blinds, pixel: pixel, overlap: overlap, ring: ring, orbit: orbit, words: words, wordgrid: wordgrid, binary: binary, tide: tide, domino: domino })[me.face] ?? classic
    }
    component N: Num { family: me.family; weight: me.weight; sx: me.sx; sy: me.sy; ink: me.ink; motion: me.motion }

    // ── simple ──
    Component { id: classic; FontRow { f: me } }
    Component {
        id: banner
        FontRow {
            f: me; secs: false
            px: me.areaW * 0.92 / (0.62 * (text.length - 1) + 0.36) / me.sx * Math.min(1.08, me.em / (236 * me.areaW / 1920))
            Behavior on px { enabled: me.motion; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        }
    }
    Component {
        id: serif
        Item {
            readonly property real stem: me.em * 0.10 * me.sk
            implicitWidth: sr.implicitWidth + (pm.on ? pm.implicitWidth + me.em * 0.08 : 0); implicitHeight: sr.implicitHeight
            FontRow { id: sr; f: me; family: "Noto Serif Display"; weight: Math.max(100, me.weight - 250); px: me.em * 1.12; gap: 0 }
            Num { id: pm; readonly property bool on: me.t.pm !== "" && !me.secs; visible: on; x: sr.implicitWidth + me.em * 0.08; ch: me.t.pm.toLowerCase(); italic: true; words: true; px: me.em * 0.30; family: "Noto Serif Display"; weight: 400; ink: me.ink; motion: me.motion; y: -implicitHeight * 0.22 }
        }
    }
    Component {
        id: duo
        Item {
            implicitWidth: hr.implicitWidth + me.em * 0.10 + side.implicitWidth; implicitHeight: hr.implicitHeight
            Row { id: hr; spacing: -me.em * 0.02; Repeater { model: me.t.h.length; N { required property int index; ch: me.t.h[index] ?? ""; px: me.em * 1.35 } } }
            Column {
                id: side
                x: hr.implicitWidth + me.em * 0.10
                spacing: me.em * 0.10
                Row { Repeater { model: 2; N { required property int index; ch: me.t.m[index]; px: me.em * 0.66 } } }
                Rectangle { width: parent.width; height: Math.max(2, me.em * 0.022 * me.sk); radius: height / 2; color: me.ink; antialiasing: true }
                N { ch: me.secs ? me.t.s : me.t.pm || Qt.formatDate(new Date(), "ddd").toUpperCase(); px: me.em * 0.30; time: 380 }
            }
        }
    }
    Component {
        id: roman
        Row {
            readonly property real stem: me.em * 0.07
            spacing: me.em * 0.16
            Num { ch: Clocks.roman(Prefs.clock24h ? me.t.H : me.t.h12); px: me.em * 0.86; family: "Noto Serif Display"; weight: Math.max(200, me.weight - 200); sx: me.sx; sy: me.sy; ink: me.ink; motion: me.motion; track: me.em * 0.02 }
            Colon { d: me.em * 0.085; h: me.em * 0.86 * 0.71 * me.sy; ink: me.ink; spread: 0.2 }
            Num { ch: Clocks.roman(me.t.M); px: me.em * 0.86; family: "Noto Serif Display"; weight: Math.max(200, me.weight - 200); sx: me.sx; sy: me.sy; ink: me.ink; motion: me.motion; track: me.em * 0.02 }
        }
    }

    // ── tall ──
    Component { id: tall; PenRow { readonly property real stem: s; f: me; w: me.em * 0.52 * me.sx; h: me.em * 1.62 * me.sy; s: me.em * 0.125 * me.sk; gap: s * 0.72 } }
    Component {
        id: tower
        Column {
            id: tw
            readonly property real stem: me.em * 0.125 * me.sk
            spacing: stem * 0.9
            Repeater { model: me.secs ? 3 : 2; PenRow { required property int index; f: me; text: [me.t.hh, me.t.m, me.t.s][index]; w: me.em * 0.66 * me.sx; h: me.em * (me.secs ? 0.66 : 0.98) * me.sy; s: tw.stem; gap: tw.stem * 0.8 } }
        }
    }
    Component {
        id: stack
        Column {
            spacing: me.em * 0.09
            Repeater {
                model: me.secs ? 3 : 2
                Row {
                    id: srow
                    required property int index
                    spacing: -me.em * 0.02
                    readonly property string v: [me.t.hh, me.t.m, me.t.s][index]
                    Repeater { model: 2; Item { required property int index; implicitWidth: me.em * 0.72 * me.sx * (me.secs ? 0.85 : 1.1); implicitHeight: sn.implicitHeight; N { id: sn; anchors.horizontalCenter: parent.horizontalCenter; ch: srow.v[parent.index]; px: me.em * (me.secs ? 0.85 : 1.1) } } }
                }
            }
        }
    }
    Component {
        id: strip
        Column {
            id: tp
            readonly property real stem: me.em * 0.115 * me.sk
            spacing: stem * 0.8
            Repeater { model: 4; Item { required property int index; implicitWidth: me.em * 0.66 * me.sx; implicitHeight: pn.h + (index === 1 ? tp.stem * 1.1 : 0); Pen { id: pn; anchors.horizontalCenter: parent.horizontalCenter; ch: (me.t.hh + me.t.m)[parent.index]; w: me.em * 0.66 * me.sx; h: me.em * 0.62 * me.sy; s: tp.stem; ink: me.ink; motion: me.motion } } }
        }
    }
    Component { id: sideways; Item { implicitWidth: sd.implicitHeight; implicitHeight: sd.implicitWidth; FontRow { id: sd; f: me; secs: false; px: me.em * 1.35; anchors.centerIn: parent; rotation: 90 } } }
    Component {
        id: stairs
        Item {
            implicitWidth: me.em * 0.60 * me.sx * 4; implicitHeight: me.em * (0.74 * me.sy + 0.30 * 3)
            Repeater { model: 4; N { required property int index; ch: (me.t.hh + me.t.m)[index]; px: me.em; x: me.em * 0.60 * me.sx * index; y: me.em * 0.30 * index } }
        }
    }

    // ── wide ──
    Component { id: wide; PenRow { readonly property real stem: s; f: me; w: me.em * (me.secs ? 0.78 : 1.12) * me.sx; h: me.em * 0.62 * me.sy; s: me.em * 0.115 * me.sk; gap: s * 1.05 } }
    Component {
        id: horizon
        PenRow {
            readonly property real stem: s
            f: me; text: me.t.hh + ":" + me.t.m; s: Math.max(2, me.em * 0.026 * me.sk); gap: me.areaW * 0.014
            w: (me.areaW * 0.94 * me.sx - 4 * gap - s * 1.12) / 4; h: me.em * 0.70 * me.sy
        }
    }
    Component {
        id: thread
        Item {
            readonly property real stem: pr.s
            readonly property real span: Math.max(me.areaW, pr.implicitWidth + me.em * 0.7)
            implicitWidth: span; implicitHeight: pr.implicitHeight
            Behavior on width { NumberAnimation { duration: 300 } }
            PenRow { id: pr; anchors.horizontalCenter: parent.horizontalCenter; f: me; text: me.t.hh + ":" + me.t.m + (me.secs ? ":" + me.t.s : ""); w: me.em * 0.36 * me.sx; h: me.em * 0.62 * me.sy; s: Math.max(2, me.em * 0.030 * me.sk); gap: me.em * 0.13 }
            Rectangle { x: -40; width: pr.x - me.em * 0.13 + 40; height: pr.s; y: parent.height - height; color: me.ink; antialiasing: true }
            Rectangle { x: pr.x + pr.implicitWidth + me.em * 0.13; width: parent.span - x + 40; height: pr.s; y: parent.height - height; color: me.ink; antialiasing: true }
        }
    }
    Component {
        id: timeline
        Item {
            id: tl
            readonly property real stem: me.em * 0.05
            readonly property real len: me.areaW * 0.86
            readonly property real k: (me.t.H * 60 + me.t.M) / 1440
            implicitWidth: len; implicitHeight: me.em * (0.36 * me.sy + 0.44)
            Repeater {
                model: 97
                Rectangle {
                    required property int index
                    readonly property bool hour: index % 4 === 0
                    readonly property bool six: index % 24 === 0
                    width: Math.max(1.5, me.em * (six ? 0.022 : hour ? 0.015 : 0.009)); height: me.em * (six ? 0.17 : hour ? 0.11 : 0.06); radius: width / 2
                    x: tl.len * index / 96 - width / 2; y: tl.implicitHeight - me.em * 0.17 - height / 2 - me.em * 0.02
                    color: me.ink; opacity: index / 96 <= tl.k ? 1 : 0.42; antialiasing: true
                }
            }
            Repeater { model: 5; Num { required property int index; ch: Prefs.clock24h ? String(index * 6).padStart(2, "0") : ["12", "6", "12", "6", "12"][index]; px: me.em * 0.10; weight: 600; ink: me.ink; opacity: 0.8; motion: false; x: tl.len * index / 4 - width / 2; y: tl.implicitHeight - height } }
            Item {
                x: tl.len * tl.k
                Behavior on x { enabled: me.motion; NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
                Rectangle { width: Math.max(3, me.em * 0.035); height: me.em * 0.27; radius: width / 2; x: -width / 2; y: tl.implicitHeight - me.em * 0.19 - height / 2; color: me.ink; antialiasing: true }
                FontRow { id: tr; f: me; secs: false; px: me.em * 0.50; y: 0; x: Math.max(-tl.len * tl.k, Math.min(tl.len * (1 - tl.k) - implicitWidth, -implicitWidth / 2)) }
            }
        }
    }
    Component {
        id: corners
        Item {
            id: cn
            implicitWidth: me.areaW * 0.94; implicitHeight: me.areaH * 0.80
            Repeater {
                model: 4
                N { required property int index; ch: (me.t.hh + me.t.m)[index]; px: me.em * 1.25; x: index % 2 ? cn.width - implicitWidth : 0; y: index < 2 ? 0 : cn.height - implicitHeight }
            }
        }
    }

    // ── mechanical ──
    Component { id: flip; Row { readonly property real stem: me.em * 0.12; spacing: me.em * 0.09; Repeater { model: me.secs ? 3 : 2; FlipCard { required property int index; f: me; v: [Prefs.clock24h ? me.t.hh : me.t.h, me.t.m, me.t.s][index]; px: me.em * 0.88; w: me.em * 1.26 * me.sx; h: me.em * 1.02 * me.sy } } } }
    Component {
        id: roll
        Row {
            Repeater {
                model: me.secs ? 8 : 5
                Loader {
                    id: rc
                    required property int index
                    readonly property string v: (me.t.hh + ":" + me.t.m + ":" + me.t.s)[index]
                    sourceComponent: index % 3 === 2 ? rcol : rnum
                    Component { id: rnum; Reel { f: me; v: Number(rc.v); count: [3, 10, 0, 6, 10, 0, 6, 10][rc.index]; px: me.em * 0.92; cell: px * 0.92 * me.sy } }
                    Component { id: rcol; Item { implicitWidth: me.em * 0.26; implicitHeight: me.em * 0.92 * 0.92 * me.sy * 2.72; Colon { anchors.centerIn: parent; d: me.em * 0.15 * me.sk; h: me.em * 0.67; ink: me.ink } } }
                }
            }
        }
    }
    Component {
        id: seven
        Row {
            id: sg
            readonly property real stem: me.em * 0.105 * me.sk
            spacing: me.em * 0.10
            Repeater {
                model: me.secs ? 8 : 5
                Loader {
                    id: sc
                    required property int index
                    readonly property string v: (me.t.h.padStart(2, " ") + ":" + me.t.m + ":" + me.t.s)[index]
                    sourceComponent: index % 3 === 2 ? scol : snum
                    Component { id: snum; Seg { ch: sc.v; w: me.em * 0.50 * me.sx; h: me.em * 0.90 * me.sy; s: sg.stem; ink: me.ink; motion: me.motion } }
                    Component { id: scol; Colon { d: sg.stem; h: me.em * 0.90 * me.sy; ink: me.ink; spread: 0.2 } }
                }
            }
        }
    }
    component DotRow: Row {
        id: dr
        property real cell: me.em * 0.118
        property real fill: 0.84
        property bool square: false
        property real off: 0.16
        readonly property real stem: cell * fill
        spacing: cell
        Repeater {
            model: (me.secs ? 8 : 5)
            Loader {
                id: dc
                required property int index
                readonly property string v: (me.t.hh + ":" + me.t.m + ":" + me.t.s)[index]
                sourceComponent: index % 3 === 2 ? dcol : dnum
                Component { id: dnum; Dots { ch: dc.v; cell: dr.cell; fill: dr.fill; square: dr.square; off: dr.off; ink: me.ink; motion: me.motion } }
                Component { id: dcol; Item { implicitWidth: dr.cell; implicitHeight: dr.cell * 7; Repeater { model: 2; Rectangle { required property int index; width: dr.cell * dr.fill; height: width; radius: dr.square ? 0 : width / 2; x: dr.cell * (1 - dr.fill) / 2; y: dr.cell * (index ? 4.5 : 2.5) - height / 2; color: me.ink; antialiasing: true } } } }
            }
        }
    }
    Component { id: dots; DotRow { fill: Math.min(0.96, 0.84 * Math.sqrt(me.sk)) } }
    Component { id: pixel; DotRow { square: true; fill: 0.95; off: 0; cell: me.em * 0.112 } }
    Component {
        id: type
        Item {
            id: tyw
            readonly property real stem: me.em * 0.05
            readonly property string want: "It’s " + (Prefs.clock24h ? me.t.hm : me.t.hm + " " + me.t.pm)
            property string shown: want
            implicitWidth: tyr.implicitWidth; implicitHeight: tyr.implicitHeight * 0.86
            onWantChanged: if (!me.motion || Prefs.reduceMotion) shown = want; else keys.start()
            // erases back to the first different letter, then types the rest; no blinking caret, so nothing redraws in between
            Timer { id: keys; interval: 70; repeat: true; onTriggered: { let i = 0; while (i < tyw.shown.length && tyw.shown[i] === tyw.want[i]) i++; if (tyw.shown.length > i) tyw.shown = tyw.shown.slice(0, -1); else if (i < tyw.want.length) tyw.shown = tyw.want.slice(0, i + 1); else stop(); } }
            Row {
                id: tyr
                y: -implicitHeight * 0.07; spacing: me.em * 0.05
                Text { text: tyw.shown; color: me.ink; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: me.em * 0.46; font.weight: Math.min(800, me.weight); renderType: Text.CurveRendering }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: me.em * 0.25; height: me.em * 0.48; radius: me.em * 0.03; color: me.ink; opacity: 0.55; antialiasing: true }
            }
        }
    }

    // ── unusual ──
    Component {
        id: liquid
        Item {
            id: lq
            readonly property real w: me.em * 0.56 * me.sx
            readonly property real d: me.em * 0.135 * Math.max(0.9, Math.pow(me.sk, 0.6))      // drop size
            readonly property real k: me.em * 0.52 * me.sy                     // height unit
            readonly property real stem: d
            readonly property string v: me.t.hh + me.t.m
            readonly property var xs: [0, w + d * 0.75, 2 * w + d * 3.35, 3 * w + d * 4.1]
            implicitWidth: xs[3] + w; implicitHeight: k * 1.7
            Buffer {
                id: drops
                anchors.fill: parent; anchors.margins: -lq.d
                ss: Math.min(2, me.ss)
                Repeater {
                    model: 120
                    Rectangle {
                        id: bl
                        required property int index
                        readonly property int dg: Math.floor(index / 30)
                        readonly property var p: Clocks.blobs[lq.v[dg]] ? Clocks.blobs[lq.v[dg]][index % 30] : [0.5, 0.85]
                        property real gx: p[0]
                        property real gy: p[1]
                        Behavior on gx { enabled: me.motion && !Prefs.reduceMotion; NumberAnimation { duration: 700 + bl.index % 30 * 24; easing.type: Easing.InOutBack; easing.overshoot: 1.1 } }
                        Behavior on gy { enabled: me.motion && !Prefs.reduceMotion; NumberAnimation { duration: 700 + bl.index % 30 * 24; easing.type: Easing.InOutQuart } }
                        width: lq.d; height: width; radius: width / 2; antialiasing: true; color: me.ink
                        x: lq.d + lq.xs[dg] + gx * lq.w - width / 2; y: lq.d + gy * lq.k - height / 2
                    }
                }
                Repeater { model: 2; Rectangle { required property int index; width: lq.d * 1.15; height: width; radius: width / 2; antialiasing: true; color: me.ink; x: lq.d + 2 * lq.w + lq.d * 2.05 - width / 2; y: lq.d + lq.k * (index ? 1.18 : 0.52) - height / 2 } }
            }
            Buffer { id: lb; anchors.fill: drops; ss: 1; MultiEffect { anchors.fill: parent; source: drops.tex; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: Math.max(4, Math.min(64, Math.round(lq.d * 1.25))) } }
            Fx { anchors.fill: drops; a: lb.tex; mode: 1; cut: 0.42 }
        }
    }
    // stroke digits with their inside removed
    component Hollow: Item {
        id: ho
        property real w: me.em * 0.60 * me.sx
        property real h: me.em * 1.0 * me.sy
        property real s: me.em * 0.17
        property real line: me.em * 0.030 * me.sk
        property bool round: true
        property alias row: outer
        implicitWidth: outer.implicitWidth; implicitHeight: outer.implicitHeight
        Buffer { id: oa; anchors.fill: parent; anchors.margins: -4; ss: me.ss; PenRow { id: outer; x: 4; y: 4; f: me; w: ho.w; h: ho.h; s: ho.s; gap: ho.s * 0.62; round: ho.round } }
        Buffer {
            id: ob; anchors.fill: parent; anchors.margins: -4; ss: me.ss
                PenRow { x: 4; y: 4; f: me; w: ho.w; h: ho.h; s: ho.s; gap: outer.gap; round: ho.round; inset: ho.line }      // the same digits with a thinner pen
        }
        Fx { anchors.fill: oa; a: oa.tex; b: ob.tex; mode: 0 }
    }
    Component { id: outline; Hollow { readonly property real stem: line } }
    Component {
        id: neon
        Item {
            readonly property real stem: me.em * 0.03
            implicitWidth: tube.implicitWidth; implicitHeight: tube.implicitHeight
            Hollow { id: tube; s: me.em * 0.105; line: me.em * 0.018 * me.sk; round: true; w: me.em * 0.50 * me.sx; h: me.em * 0.86 * me.sy }
            Buffer { id: gsrc; anchors.fill: parent; anchors.margins: -me.em * 0.20; ss: 1; PenRow { x: me.em * 0.20; y: me.em * 0.20; f: me; s: tube.s * 0.8; w: tube.w; h: tube.h; gap: tube.s * 0.62 + tube.s * 0.0 ; round: true } }
            MultiEffect { anchors.fill: gsrc; source: gsrc.tex; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: Math.max(6, Math.min(64, Math.round(me.em * 0.17))); opacity: 0.62 }
        }
    }
    Component { id: beads; PenRow { readonly property real stem: s; f: me; s: me.em * 0.070 * Math.pow(me.sk, 0.5); w: me.em * 0.52 * me.sx; h: me.em * 0.92 * me.sy; gap: me.em * 0.13; round: true; dash: [0.01, 1.42] } }
    Component {
        id: blinds
        Item {
            readonly property real stem: me.em * 0.05
            implicitWidth: bf.implicitWidth; implicitHeight: bf.implicitHeight
            Buffer { id: bs; anchors.fill: parent; ss: me.ss; FontRow { id: bf; f: me; weight: Math.min(900, me.weight + 200); px: me.em * 1.12 } }
            Fx { anchors.fill: parent; a: bs.tex; mode: 2; n: 11; cut: 0.30 }
        }
    }
    Component {
        id: overlap
        Item {
            implicitWidth: Math.max(ov1.implicitWidth, ov2.implicitWidth + me.em * 0.52); implicitHeight: ov1.implicitHeight * 1.62
            component Pair: Row { id: pa; property string v; spacing: -me.em * 0.05; Repeater { model: 2; N { required property int index; ch: pa.v[index]; px: me.em * 1.45; weight: Math.min(900, me.weight + 150) } } }
            Pair { id: ov1; v: me.t.hh; opacity: 0.92 }
            Pair { id: ov2; v: me.t.m; opacity: 0.55; x: me.em * 0.52; y: ov1.implicitHeight * 0.62 }
        }
    }
    component Ticks: Item {
        id: tk
        property int lit: 0
        property int n: 60
        Repeater {
            model: tk.n
            Item {
                required property int index
                anchors.fill: parent; rotation: index * 360 / tk.n
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: Math.max(2, tk.width * (parent.index % 5 ? 0.008 : 0.013)); height: tk.width * 0.055; radius: width / 2; color: me.ink; antialiasing: true; opacity: parent.index <= tk.lit ? 1 : 0.28; Behavior on opacity { enabled: me.motion; NumberAnimation { duration: 500 } } }
            }
        }
    }
    Component {
        id: ring
        Item {
            readonly property real stem: me.em * 0.09
            implicitWidth: me.em * 2.1; implicitHeight: implicitWidth
            Ticks { anchors.fill: parent; lit: me.secs ? me.t.S : me.t.M }
            FontRow { anchors.centerIn: parent; f: me; secs: false; px: me.em * 0.60 }
            Num { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.70; ch: me.t.pm; px: me.em * 0.17; weight: 600; ink: me.ink; motion: me.motion; track: me.em * 0.02 }
        }
    }
    Component {
        id: orbit
        Item {
            id: or
            readonly property real stem: me.em * 0.10
            implicitWidth: me.em * 2.2; implicitHeight: implicitWidth
            property real ang: me.t.M * 6
            Behavior on ang { enabled: me.motion; RotationAnimation { duration: 900; direction: RotationAnimation.Shortest; easing.type: Easing.InOutCubic } }
            Rectangle { anchors.centerIn: parent; width: me.em * 1.72; height: width; radius: width / 2; color: "transparent"; border.width: Math.max(2, me.em * 0.018); border.color: me.ink; opacity: 0.45; antialiasing: true }
            Row { anchors.centerIn: parent; spacing: -me.em * 0.02; Repeater { model: me.t.h.length; N { required property int index; ch: me.t.h[index] ?? ""; px: me.em * 1.05 } } }
            Item {
                width: me.em * 0.48; height: width
                x: or.width / 2 + Math.sin(or.ang * Math.PI / 180) * me.em * 0.86 - width / 2; y: or.height / 2 - Math.cos(or.ang * Math.PI / 180) * me.em * 0.86 - height / 2
                Rectangle { anchors.fill: parent; radius: width / 2; color: me.ink; opacity: 0.38; antialiasing: true }
                Row { anchors.centerIn: parent; Repeater { model: 2; N { required property int index; ch: me.t.m[index]; px: me.em * 0.27; sx: 1; sy: 1 } } }
            }
            Rectangle { visible: me.secs; width: me.em * 0.07; height: width; radius: width / 2; color: me.ink; antialiasing: true; x: or.width / 2 + Math.sin(me.t.S * Math.PI / 30) * me.em * 0.68 - width / 2; y: or.height / 2 - Math.cos(me.t.S * Math.PI / 30) * me.em * 0.68 - height / 2; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
        }
    }
    Component {
        id: words
        Column {
            readonly property real stem: me.em * 0.07 * me.sk
            readonly property var ls: Clocks.words(me.t)
            spacing: -me.em * 0.05
            Repeater { model: 2; N { required property int index; x: (parent.implicitWidth - implicitWidth) * me.align; words: true; ch: parent.ls[index]; px: me.em * 0.62; track: -me.em * 0.012 } }
        }
    }
    Component {
        id: wordgrid
        Grid {
            readonly property real stem: me.em * 0.028
            readonly property var on: Clocks.lit(me.t)
            readonly property real cw: me.em * 0.200 * me.sx
            readonly property real chh: me.em * 0.205 * me.sy
            columns: 11
            Repeater {
                model: 110
                Item {
                    required property int index
                    readonly property bool lit: parent.on[index] === true
                    width: parent.cw; height: parent.chh
                    Text { anchors.centerIn: parent; text: Clocks.grid[Math.floor(parent.index / 11)][parent.index % 11]; color: me.ink; font.family: "Inter Display"; font.pixelSize: me.em * 0.155; font.weight: Math.min(900, me.weight + 50); renderType: Text.CurveRendering; opacity: parent.lit ? 1 : 0.20; Behavior on opacity { enabled: me.motion; NumberAnimation { duration: 700 } } }
                }
            }
        }
    }
    Component {
        id: binary
        Row {
            id: bi
            readonly property real stem: d * 0.6
            readonly property real d: me.em * 0.26
            readonly property string v: me.t.hh + me.t.m + me.t.s
            spacing: d * 0.42
            Repeater {
                model: me.secs ? 6 : 4
                Column {
                    id: bc
                    required property int index
                    readonly property int n: Number(bi.v[index])
                    leftPadding: index > 0 && index % 2 === 0 ? bi.d * 0.55 : 0
                    spacing: bi.d * 0.34
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            readonly property int bit: 8 >> index
                            readonly property bool on: (bc.n & bit) !== 0
                            readonly property bool used: bit <= [2, 8, 4, 8, 4, 8][bc.index]
                            width: bi.d * me.sx; height: bi.d; radius: height / 2; color: me.ink; antialiasing: true
                            opacity: on ? 1 : used ? 0.24 : 0
                            Behavior on opacity { enabled: me.motion; NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }
                        }
                    }
                    Num { x: bc.leftPadding + (bi.d * me.sx - width) / 2; ch: bi.v[bc.index]; px: bi.d * 0.72; weight: 600; ink: me.ink; motion: me.motion }
                }
            }
        }
    }
    // outlined digits that fill up as the hour passes
    Component {
        id: tide
        Item {
            id: td
            readonly property real stem: me.em * 0.03
            implicitWidth: shell.implicitWidth; implicitHeight: shell.implicitHeight
            property real level: me.t.M / 60
            Behavior on level { enabled: me.motion; NumberAnimation { duration: 1400; easing.type: Easing.InOutCubic } }
            Hollow { id: shell; s: me.em * 0.21; line: me.em * 0.022 * me.sk; w: me.em * 0.66 * me.sx; h: me.em * 1.02 * me.sy }
            Buffer {
                id: full
                anchors.fill: parent; ss: me.ss
                PenRow { f: me; s: shell.s; w: shell.w; h: shell.h; gap: shell.row.gap; round: true; inset: me.em * 0.045 }
            }
            Fx { anchors.fill: parent; a: full.tex; mode: 3; cut: 1 - td.level * 0.94 - 0.03; n: width / (me.em * 0.42) }
        }
    }
    // hours and minutes as domino tiles
    Component {
        id: domino
        Row {
            readonly property real stem: me.em * 0.10
            spacing: me.em * 0.10
            Repeater {
                model: me.secs ? 6 : 4
                Item {
                    id: tile
                    required property int index
                    readonly property int v: Number((me.t.hh + me.t.m + me.t.s)[index])
                    implicitWidth: me.em * 0.58 * me.sx + (index % 2 && index < 5 ? me.em * 0.10 : 0); implicitHeight: me.em * 1.10 * me.sy
                    readonly property real w: me.em * 0.58 * me.sx
                    Rectangle { width: tile.w; height: parent.implicitHeight; radius: me.em * 0.12; color: me.ink; opacity: 0.24; antialiasing: true }
                    Rectangle { x: tile.w * 0.16; width: tile.w * 0.68; height: Math.max(2, me.em * 0.012); y: (parent.implicitHeight - height) / 2; color: me.ink; opacity: 0.6; antialiasing: true }
                    // the upper half holds up to six pips, the lower half the rest
                    Repeater {
                        model: 18
                        Rectangle {
                            required property int index
                            readonly property int c: index % 9
                            readonly property int n: index < 9 ? Math.min(6, tile.v) : Math.max(0, tile.v - 6)
                            readonly property bool on: [[], [4], [2, 6], [2, 4, 6], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 3, 6, 2, 5, 8]][n].includes(c)
                            width: me.em * 0.115; height: width; radius: width / 2; color: me.ink; antialiasing: true
                            x: tile.w * (0.24 + 0.26 * (c % 3)) - width / 2
                            y: tile.implicitHeight * ((index < 9 ? 0.105 : 0.605) + 0.145 * Math.floor(c / 3)) - height / 2
                            scale: on ? 1 : 0
                            Behavior on scale { enabled: me.motion; NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
                        }
                    }
                }
            }
        }
    }
}
