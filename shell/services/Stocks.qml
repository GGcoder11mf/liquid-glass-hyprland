pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The watchlist, shared by every Stocks widget (stocks.json), and the prices while one is shown (scripts/stocks.py).
Singleton {
    id: root
    property int users: 0
    property string editing: ""                  // the widget whose list is being changed
    property var symbols: ["^NSEI", "^BSESN", "RELIANCE.NS", "AAPL", "GOOGL", "BTC-USD"]
    property var quotes: ({})
    property bool offline: false
    readonly property string script: Quickshell.shellPath("../scripts/stocks.py")
    readonly property bool active: users > 0 && !Windows.fullscreen && !Shell.locked
    readonly property bool trading: symbols.some(s => quotes[s]?.open)
    FileView {
        id: file
        path: Prefs.stateDir + "/stocks.json"; printErrors: false; watchChanges: true; atomicWrites: true
        onFileChanged: reload()
        onLoaded: { try { const l = JSON.parse(text()).symbols; if (Array.isArray(l)) root.symbols = l.filter(x => typeof x === "string"); } catch (e) {} root.refresh(); }
    }
    function keep(l: var): void { symbols = l; file.setText(JSON.stringify({ symbols: l })); refresh(); }
    function add(s: string): void { if (!symbols.includes(s)) keep([s, ...symbols]); }
    function remove(s: string): void { keep(symbols.filter(x => x !== s)); }
    function up(s: string): void { const i = symbols.indexOf(s), l = symbols.slice(); if (i > 0) { l.splice(i - 1, 0, l.splice(i, 1)[0]); keep(l); } }
    function refresh(): void { if (active && symbols.length) { if (p.running) p.again = true; else p.running = true; } }
    function price(q: var): string { return q.price.toLocaleString(Qt.locale(q.cur === "INR" ? "en_IN" : "en_US"), "f", q.price >= 100000 ? 0 : q.price < 1 ? 4 : 2); }
    function change(q: var): real { return q.prev ? (q.price / q.prev - 1) * 100 : 0; }
    function pct(q: var): string { const c = change(q); return (c > 0 ? "+" : c < 0 ? "−" : "") + Math.abs(c).toFixed(2) + "%"; }
    // indices are known by their name, companies by their symbol
    function head(q: var): string { return q.sym.startsWith("^") && q.name ? q.name : short(q.sym); }
    function tail(q: var): string { return q.sym.startsWith("^") ? "Index · " + short(q.sym) : q.name; }
    function short(s: string): string { return s.replace(/^\^/, "").replace(/\.(NS|BO)$/, "").replace(/-USD$/, ""); }
    Timer { interval: root.trading ? 60000 : 600000; running: root.active; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Process {
        id: p
        property bool again: false
        command: ["python3", root.script, "quote", ...root.symbols]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text), m = {}; for (const q of l) m[q.sym] = q; root.quotes = m; root.offline = l.length === 0; } catch (e) { root.offline = true; } } }
        onExited: if (again) { again = false; running = true; }
    }
}
