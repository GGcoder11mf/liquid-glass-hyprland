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
        sourceComponent: ({ classic: classic, banner: banner, serif: serif, duo: duo, tall: tall, tower: tower, stack: stack,
            wide: wide, flip: flip, seven: seven, dots: dots, liquid: liquid,
            outline: outline, pixel: pixel })[me.face] ?? classic
    }
    component N: Num { family: me.family; weight: me.weight; sx: me.sx; sy: me.sy; ink: me.ink; motion: me.motion }

    // ── simple ──
    Component { id: classic; FontRow { f: me } }
    Component {
        id: banner
        FontRow {
            f: me; secs: false
            // before the screen's size is known this would be 0 / 0: not a number, and a row sized with that never settles
            readonly property bool known: me.areaW > 0 && me.em > 0 && me.sx > 0
            readonly property real goal: known ? me.areaW * 0.92 / (0.62 * Math.max(1, text.length - 1) + 0.36) / me.sx * Math.min(1.08, me.em / (236 * me.areaW / 1920)) : 0
            property bool shown: false
            function size(): void {
                if (!(goal > 0)) return;
                if (shown && me.motion) { grow.to = goal; grow.restart(); }
                else { grow.stop(); px = goal; shown = true; }            // the first size is simply there
            }
            px: 1
            onGoalChanged: size()
            Component.onCompleted: size()
            NumberAnimation on px { id: grow; running: false; duration: 600; easing.type: Easing.OutCubic }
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

    // ── wide ──
    Component { id: wide; PenRow { readonly property real stem: s; f: me; w: me.em * (me.secs ? 0.78 : 1.12) * me.sx; h: me.em * 0.62 * me.sy; s: me.em * 0.115 * me.sk; gap: s * 1.05 } }

    // ── mechanical ──
    Component { id: flip; Row { readonly property real stem: me.em * 0.12; spacing: me.em * 0.09; Repeater { model: me.secs ? 3 : 2; FlipCard { required property int index; f: me; v: [Prefs.clock24h ? me.t.hh : me.t.h, me.t.m, me.t.s][index]; px: me.em * 0.88; w: me.em * 1.26 * me.sx; h: me.em * 1.02 * me.sy } } } }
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
    // outlined digits that fill up as the hour passes
    // hours and minutes as domino tiles
}
