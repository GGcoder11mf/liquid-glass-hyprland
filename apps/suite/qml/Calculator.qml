import QtQuick
import Kit
Frame {
    id: w
    title: "Calculator"
    plain: true
    property string mode: Os.setting("mode", "basic")
    property bool tape: Os.setting("tape", false)
    readonly property real padW: mode === "basic" ? 260 : mode === "convert" ? 420 : mode === "sci" || mode === "graph" ? 560 : 460
    readonly property real padH: mode === "basic" ? 430 : mode === "convert" ? 440 : mode === "sci" ? 430 : mode === "graph" ? 620 : 560
    // the compositor owns the size of a floating window, so ask it for the new one
    readonly property real wantW: padW + (tape ? 230 : 0)
    width: wantW; height: padH
    minimumWidth: wantW; maximumWidth: wantW; minimumHeight: padH; maximumHeight: padH
    onWantWChanged: fitLater.restart()
    onPadHChanged: fitLater.restart()
    Timer { id: fitLater; interval: 30; onTriggered: { w.width = w.wantW; w.height = w.padH; if (w.active) Sys.hypr(`hl.dsp.window.resize({ x = ${w.wantW}, y = ${w.padH} })`); } }
    onModeChanged: { Os.setSetting("mode", mode); clearAll(); mode === "convert" ? conv.take() : keys.forceActiveFocus(); }
    onTapeChanged: Os.setSetting("tape", tape)

    property string ex: ""                 // what is being typed
    property bool fresh: true              // next digit starts over (a result is showing)
    property string err: ""
    property string ans: "0"
    property string shownAns: "0"
    property string sub: ""                // the finished calculation above the result
    property bool deg: Os.setting("deg", true)
    property bool inv: false
    property string mem: "0"
    property var hist: Os.setting("hist", [])
    property int base: 10
    property int bits: 64
    property bool sgn: true
    property string ians: "0"
    readonly property bool prog: mode === "prog"
    readonly property var live: { if (ex === "") return ({ ok: false }); return prog ? Sys.icalc(ex, base, bits, sgn, ians) : Sys.calc(ex, deg, 0, ans, {}); }
    readonly property var ival: prog ? (live.ok ? live : Sys.icalc(fresh ? "0x" + ians : "0", base, bits, sgn, ians)) : ({})
    onDegChanged: Os.setSetting("deg", deg)
    readonly property string big: err ? err : fresh ? shownAns : ex === "" ? "0" : pretty(ex)
    function pretty(s) { return s.replace(/\*/g, "×").replace(/\//g, "÷").replace(/-/g, "−").replace(/(^|[^\d.a-zA-Z])(\d{4,})/g, (m, a, d) => prog ? m : a + d.replace(/\B(?=(\d{3})+(?!\d))/g, ",")); }
    function put(t) {
        err = "";
        const op = /^([+\-*\/^!%²³]|mod| AND | OR | XOR | NAND | NOR | << | >> | ROL | ROR )/.test(t);
        if (fresh) { ex = op && !(t === "-" && ans === "0") ? (prog ? "ANS" : "ans") : ""; if (ex && /^-?[\d.]+$/.test(plainAns()) && !prog) ex = plainAns(); fresh = false; }
        if (/^[+*\/]$/.test(t) && /[+\-*\/]$/.test(ex)) ex = ex.replace(/[+\-*\/]+$/, "");
        if (t === "." ) { const m = ex.match(/[\d.]*$/)[0]; if (m.includes(".")) return; if (m === "") t = "0."; }
        ex += t;
    }
    function plainAns() { return shownAns.replace(/,/g, "").replace(/−/g, "-"); }
    function fn(t) { put(t + "("); }
    function clearAll() { ex = ""; err = ""; fresh = true; ans = "0"; shownAns = "0"; ians = "0"; sub = ""; }
    function back() { if (err) { err = ""; return; } if (fresh) { clearAll(); return; } ex = ex.replace(/( (AND|OR|XOR|NAND|NOR|<<|>>|ROL|ROR) |[a-z⁻¹]+\d*\(|ans|ANS|mod|.)$/, ""); if (ex === "") { fresh = true; shownAns = "0"; ans = "0"; ians = "0"; } }
    function equals() {
        if (ex === "" || fresh) return;
        const r = live;
        if (!r.ok) { err = r.error; return; }
        sub = pretty(ex) + " =";
        if (prog) { ians = r.hex; shownAns = r["b" + base]; } else { ans = r.raw; shownAns = r.text; }
        hist = [{ e: pretty(ex), r: shownAns, raw: prog ? r.hex : r.raw, p: prog }].concat(hist).slice(0, 100); Os.setSetting("hist", hist);
        ex = ""; fresh = true;
    }
    function neg() { if (fresh) { ex = shownAns === "0" ? "-" : "-(" + (prog ? "ANS" : plainAns()) + ")"; fresh = false; return; } const m = ex.match(/^(.*?)(-?)(\(-)?([\d.A-F]+\)?)$/); if (!m) { ex += "-"; return; } if (m[3]) ex = m[1] + m[4].replace(/\)$/, ""); else if (m[2] && (m[1] === "" || /[+\-*\/^(]$/.test(m[1]))) ex = m[1] + m[4]; else ex = m[1] + m[2] + (m[1] + m[2] === "" ? "-" + m[4] : "(-" + m[4] + ")"); }
    function valueRaw() { return fresh ? ans : live.ok ? live.raw : "0"; }
    function memo(o) { if (o === "MC") mem = "0"; else if (o === "MR") { if (fresh) { ex = ""; fresh = false; } ex += Sys.calc(mem, deg, 0, "0", {}).text.replace(/,/g, ""); } else mem = Sys.calc(`(${mem})${o === "M+" ? "+" : "-"}(${valueRaw()})`, deg, 0, "0", {}).raw; }
    function setBase(b) { if (!prog || b === base) { base = b; return; } const v = live.ok ? live.hex : ians; base = b; ians = v; shownAns = Sys.icalc("ANS", b, bits, sgn, v)["b" + b]; ex = ""; fresh = true; sub = ""; }
    function key(e) {
        const t = e.text, c = e.modifiers & Qt.ControlModifier;
        if (c && e.key === Qt.Key_C) { Os.copyText(fresh ? plainAns() : live.ok ? (prog ? live["b" + base].replace(/[ ,]/g, "") : live.text.replace(/,/g, "").replace(/−/g, "-")) : ex); return true; }
        if (c && e.key === Qt.Key_V) { const p = Os.pasteText().trim().replace(/\s*=\s*$/, ""); if (p && p.length < 300 && !p.includes("\n")) put(p.replace(/−/g, "-").replace(/×/g, "*").replace(/÷/g, "/")); return true; }
        if (c && e.key === Qt.Key_H) { tape = !tape; return true; }
        if (c && e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { mode = ["basic", "sci", "prog", "convert", "graph"][e.key - Qt.Key_1]; return true; }
        if (c) return false;
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || t === "=") { equals(); return true; }
        if (e.key === Qt.Key_Backspace) { back(); return true; }
        if (e.key === Qt.Key_Escape || e.key === Qt.Key_Delete) { clearAll(); return true; }
        if (!t) return false;
        if (prog) { const u = t.toUpperCase(); if (/[0-9A-F]/.test(u)) { const d = parseInt(u, 16); if (d < base) put(u); return true; } if ("&|~()+-*/%^".includes(t)) { put(({ "&": " AND ", "|": " OR ", "^": " XOR ", "%": " MOD " })[t] ?? t); return true; } return t === "<" ? (put(" << "), true) : t === ">" ? (put(" >> "), true) : false; }
        if (t === ",") { put("."); return true; }
        if (/^[0-9.+\-*\/^!%()a-zπ√]$/i.test(t)) { put(t === "p" && /[^a-z]$|^$/.test(ex) ? "π" : t); return true; }
        return false;
    }
    Shortcut { sequence: "Ctrl+1"; onActivated: w.mode = "basic" }
    Shortcut { sequence: "Ctrl+2"; onActivated: w.mode = "sci" }
    Shortcut { sequence: "Ctrl+3"; onActivated: w.mode = "prog" }
    Shortcut { sequence: "Ctrl+4"; onActivated: w.mode = "convert" }
    Shortcut { sequence: "Ctrl+5"; onActivated: w.mode = "graph" }
    Item { id: keys; anchors.fill: parent; focus: true; Keys.onPressed: e => { if (w.mode === "convert" || w.mode === "graph") return; e.accepted = w.key(e); } }
    Component.onCompleted: mode === "convert" ? Qt.callLater(conv.take) : keys.forceActiveFocus()

    IconBtn { id: mb; x: w.padW - 40; y: 10; icon: "calculate"; tip: "Kind of calculator"; onClicked: w.menu.popupAt(mb, [["basic", "Basic", "1"], ["sci", "Scientific", "2"], ["prog", "Programmer", "3"], ["convert", "Convert", "4"], ["graph", "Graph", "5"]].map(m => ({ text: m[1], shortcut: "⌃" + m[2], checked: w.mode === m[0], action: () => w.mode = m[0] })).concat([{ sep: true }, { text: "History", shortcut: "⌃H", checked: w.tape, action: () => w.tape = !w.tape }])) }

    // display
    Item {
        visible: w.mode !== "convert" && w.mode !== "graph"
        x: 16; y: 44; width: w.padW - 32; height: 92
        Txt { width: parent.width; height: 20; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; font.pixelSize: 15; color: Theme.text2; text: w.fresh ? w.sub : w.live.ok && w.ex !== "" && (w.prog || !/^[\d.]+$/.test(w.ex)) ? "= " + (w.prog ? w.live["b" + w.base] : w.live.text) : "" }
        Txt {
            id: bigT
            y: 22; width: parent.width; height: 62; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter; elide: Text.ElideLeft
            text: w.big; color: w.err ? Theme.orange : Theme.text
            font.family: Theme.display; font.weight: Font.Light; font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(20, Math.min(w.err ? 24 : 50, 50 * width / Math.max(width, fm.advanceWidth(w.big) + 6)))
            FontMetrics { id: fm; font.family: Theme.display; font.weight: Font.Light; font.pixelSize: 50 }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: w.menu.popup([{ text: "Copy", action: () => Os.copyText(w.fresh ? w.plainAns() : w.live.ok ? w.live.text : w.ex) }, { text: "Paste", action: () => w.put(Os.pasteText().trim()) }]) }
        }
        Txt { visible: w.mode === "sci"; y: 70; text: (w.deg ? "Deg" : "Rad") + (w.mem !== "0" ? "   M" : ""); font.pixelSize: 11; color: Theme.text2 }
    }
    component K: Rectangle {
        id: k
        property string t
        property string kind: "num"          // num op fn eq
        property bool on: false
        property int size: 22
        signal hit
        radius: Math.min(width, height) / 2
        readonly property color base: kind === "op" || kind === "eq" ? "#ff9f0a" : kind === "fn" ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.13)) : Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.62)
        color: ma.pressed ? (kind === "op" || kind === "eq" ? "#ffc163" : Theme.fillPress) : on ? Qt.rgba(1, 0.62, 0.04, 0.45) : ma.containsMouse ? (kind === "op" || kind === "eq" ? "#ffac2b" : Qt.tint(base, Theme.fill)) : base
        Behavior on color { ColorAnimation { duration: 90 } }
        opacity: enabled ? 1 : 0.35
        border.width: kind === "op" || kind === "eq" ? 0 : 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.5)
        Txt { visible: k.t !== "⌫"; anchors.centerIn: parent; text: k.t; font.pixelSize: k.size; font.weight: k.kind === "num" ? Font.Normal : Font.Medium; color: k.kind === "op" || k.kind === "eq" ? "white" : Theme.text }
        Sym { visible: k.t === "⌫"; anchors.centerIn: parent; text: "backspace"; size: 20 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: { k.hit(); keys.forceActiveFocus(); } }
    }
    // basic keypad (also right part of scientific)
    Grid {
        visible: w.mode === "basic" || w.mode === "sci"
        x: w.mode === "sci" ? w.padW - 252 : 14; y: 140; columns: 4; spacing: 8
        readonly property real s: 52
        Repeater {
            model: [["⌫", "fn"], ["AC", "fn"], ["%", "fn"], ["÷", "op", "/"], ["7"], ["8"], ["9"], ["×", "op", "*"], ["4"], ["5"], ["6"], ["−", "op", "-"], ["1"], ["2"], ["3"], ["+", "op", "+"], ["±", "num"], ["0"], ["."], ["=", "eq"]]
            K { required property var modelData; width: w.mode === "sci" ? 53 : 52; height: w.mode === "sci" ? 48 : 48; t: modelData[0]; kind: modelData[1] ?? "num"
                onHit: { const c = modelData[0]; c === "⌫" ? w.back() : c === "AC" ? w.clearAll() : c === "±" ? w.neg() : c === "=" ? w.equals() : w.put(modelData[2] ?? c); } }
        }
    }
    Grid {
        visible: w.mode === "sci"
        x: 14; y: 140; columns: 6; columnSpacing: 6; rowSpacing: 8
        Repeater {
            model: [["(", "("], [")", ")"], ["MC", null, "M"], ["M+", null, "M"], ["M−", null, "M"], ["MR", null, "M"],
                ["2nd", null, "2"], ["x²", "²"], ["x³", "³"], ["xʸ", "^"], ["eˣ", "e^"], ["10ˣ", "10^"],
                ["1/x", "^-1"], ["√", "√("], ["∛", "∛("], ["ʸ√x", "^(1/"], ["ln", "ln("], ["log", "log("],
                ["x!", "!"], ["sin", "sin("], ["cos", "cos("], ["tan", "tan("], ["e", "e"], ["EE", "e"],
                ["Rand", null, "R"], ["sinh", "sinh("], ["cosh", "cosh("], ["tanh", "tanh("], ["π", "π"], ["Deg", null, "D"]]
            K {
                required property var modelData
                readonly property bool trig: /^(sin|cos|tan)h?$/.test(modelData[0])
                width: 43; height: 48; size: 14; kind: "fn"
                t: modelData[2] === "D" ? (w.deg ? "Rad" : "Deg") : w.inv && trig ? modelData[0] + "⁻¹" : modelData[0]
                on: modelData[2] === "2" && w.inv
                onHit: { const c = modelData[0]; if (modelData[2] === "M") w.memo(c.replace("−", "-")); else if (c === "2nd") w.inv = !w.inv; else if (c === "Rand") { if (w.fresh) { w.ex = ""; w.fresh = false; } w.ex += Math.random().toFixed(10); } else if (modelData[2] === "D") w.deg = !w.deg; else if (w.inv && trig) w.put("a" + modelData[1]); else w.put(modelData[1]); }
            }
        }
    }
    // programmer
    Column {
        visible: w.prog; x: 16; y: 140; width: w.padW - 32; spacing: 6
        Row { spacing: 8
            Segmented { options: [{ value: 16, label: "Hex" }, { value: 10, label: "Dec" }, { value: 8, label: "Oct" }, { value: 2, label: "Bin" }]; value: w.base; onPicked: v => w.setBase(v) }
            Hover { id: bb; width: 74; height: 28; color: Theme.fill; Txt { anchors.centerIn: parent; text: w.bits + "-bit"; font.pixelSize: 12 } onClicked: w.menu.popupAt(bb, [64, 32, 16, 8].map(b => ({ text: b + "-bit", checked: w.bits === b, action: () => { w.bits = b; const r = Sys.icalc("ANS", w.base, b, w.sgn, w.ians); w.ians = r.hex; w.shownAns = r["b" + w.base]; } }))) }
            Hover { width: 82; height: 28; active: w.sgn; activeColor: Qt.rgba(1, 0.62, 0.04, 0.35); color: active ? activeColor : Theme.fill; Txt { anchors.centerIn: parent; text: w.sgn ? "Signed" : "Unsigned"; font.pixelSize: 12 } onClicked: { w.sgn = !w.sgn; w.shownAns = Sys.icalc("ANS", w.base, w.bits, w.sgn, w.ians)["b" + w.base]; } }
        }
        Repeater { model: [[16, "HEX"], [10, "DEC"], [8, "OCT"], [2, "BIN"]]
            Hover { required property var modelData; width: parent.width; height: modelData[0] === 2 && w.bits > 32 ? 34 : 20; radius: 5; tip: ""; onClicked: Os.copyText((w.ival["b" + modelData[0]] ?? "").replace(/[ ,]/g, ""))
                Txt { x: 4; height: 20; verticalAlignment: Text.AlignVCenter; text: parent.modelData[1]; font.pixelSize: 11; color: w.base === parent.modelData[0] ? "#ff9f0a" : Theme.text3; font.weight: Font.DemiBold }
                Txt { x: 40; y: parent.height > 20 ? 3 : 0; width: parent.width - 44; height: parent.height; verticalAlignment: parent.height > 20 ? Text.AlignTop : Text.AlignVCenter; text: w.ival["b" + parent.modelData[0]] ?? "0"; font.family: Theme.mono; font.pixelSize: parent.modelData[0] === 2 ? 11 : 12; wrapMode: Text.WordWrap; elide: Text.ElideNone; color: Theme.text2 } } }
        Grid {
            columns: 7; spacing: 5; topPadding: 4
            Repeater {
                model: [["AND", " AND "], ["OR", " OR "], ["D", "D"], ["E", "E"], ["F", "F"], ["⌫"], ["AC"], ["NOR", " NOR "], ["XOR", " XOR "], ["A", "A"], ["B", "B"], ["C", "C"], ["MOD", " MOD "], ["÷", "/", "op"], ["<<", " << "], [">>", " >> "], ["7", "7"], ["8", "8"], ["9", "9"], ["NOT", "~"], ["×", "*", "op"], ["ROL", " ROL "], ["ROR", " ROR "], ["4", "4"], ["5", "5"], ["6", "6"], ["(", "("], ["−", "-", "op"], ["NAND", " NAND "], ["±"], ["1", "1"], ["2", "2"], ["3", "3"], [")", ")"], ["+", "+", "op"], ["2’s", "neg"], ["FF", "FF"], ["0", "0"], ["00", "00"], ["Ans", "ANS"], ["Copy"], ["=", null, "eq"]]
                K { required property var modelData; readonly property string c: modelData[0]; readonly property bool dg: c !== "AC" && /^[0-9A-F]{1,2}$/.test(c); width: 57; height: 36; radius: 10; size: c.length > 2 ? 12 : 16; t: c; kind: modelData[2] ?? (dg ? "num" : "fn"); enabled: !dg || parseInt(c[0], 16) < w.base
                    onHit: c === "⌫" ? w.back() : c === "AC" ? w.clearAll() : c === "=" ? w.equals() : c === "±" ? w.neg() : c === "Copy" ? Os.copyText(w.fresh ? w.shownAns.replace(/[ ,]/g, "") : (w.ival["b" + w.base] ?? "").replace(/[ ,]/g, "")) : c === "2’s" ? w.neg() : w.put(modelData[1]) }
            }
        }
    }
    Converter { id: conv; visible: w.mode === "convert"; x: 0; y: 44; width: w.padW; height: parent.height - 44; active: visible; menu: w.menu }
    Plotter { visible: w.mode === "graph"; x: 14; y: 46; width: w.padW - 28; height: parent.height - 60; deg: false }
    // history
    Item {
        visible: w.tape; x: w.padW; width: 230; height: parent.height
        Rectangle { width: 1; height: parent.height; color: Theme.separator }
        Txt { x: 16; y: 14; text: "History"; font.weight: Font.Bold }
        IconBtn { x: parent.width - 40; y: 10; icon: "delete"; tip: "Clear history"; enabled: w.hist.length > 0; onClicked: { w.hist = []; Os.setSetting("hist", []); } }
        ListView {
            id: hl
            x: 8; y: 46; width: parent.width - 16; height: parent.height - 54; clip: true; model: w.hist; boundsBehavior: Flickable.StopAtBounds
            delegate: Hover {
                id: h; required property var modelData; width: hl.width; height: 46
                Txt { x: 8; y: 5; width: parent.width - 16; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: h.modelData.e; font.pixelSize: 12; color: Theme.text2 }
                Txt { x: 8; y: 22; width: parent.width - 16; horizontalAlignment: Text.AlignRight; text: h.modelData.r; font.pixelSize: 16 }
                onClicked: { if (h.modelData.p !== w.prog) return Os.copyText(h.modelData.r); if (w.fresh) { w.shownAns = h.modelData.r; if (w.prog) w.ians = h.modelData.raw; else w.ans = h.modelData.raw; w.sub = h.modelData.e + " ="; } else w.ex += h.modelData.r.replace(/,/g, "").replace(/−/g, "-"); }
                onRightClicked: w.menu.popup([{ text: "Copy Result", action: () => Os.copyText(h.modelData.r.replace(/,/g, "")) }, { text: "Copy Calculation", action: () => Os.copyText(h.modelData.e + " = " + h.modelData.r) }])
            }
        }
        Txt { anchors.centerIn: parent; visible: w.hist.length === 0; text: "No calculations yet"; color: Theme.text3 }
    }
}
