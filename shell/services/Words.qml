pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The dictionary (scripts/words.py, offline) and exchange rates over time (European Central Bank by way of frankfurter.dev:
// only the two currency codes go out).
Singleton {
    id: root
    readonly property string tool: Quickshell.shellPath("../scripts/words.py")
    // ── one answer for Spotlight, one for the Look Up panel ──
    component Ask: QtObject {
        id: a
        property string word: ""
        property var entry: null             // { word, asked, groups: [{ word, pos, senses: [{ text, examples, same }] }], near }
        property bool busy: false
        property Process p: Process {
            stdout: StdioCollector { onStreamFinished: { let r = null; try { r = JSON.parse(text); } catch (e) {} a.entry = r; a.busy = false; } }
        }
        function look(w: string): void {
            w = w.trim();
            if (w === word && (entry || busy)) return;
            word = w;
            if (!w) { p.running = false; entry = null; busy = false; return; }
            busy = true; p.command = ["python3", "-I", root.tool, "define", w]; p.running = false; p.running = true;
        }
    }
    readonly property Ask spot: Ask {}
    readonly property Ask panel: Ask {}

    // ── exchange rates ──
    readonly property var signs: ({ "$": "USD", "€": "EUR", "£": "GBP", "₹": "INR", "¥": "JPY", "₩": "KRW", dollar: "USD", dollars: "USD", euro: "EUR", euros: "EUR", pound: "GBP", pounds: "GBP", rupee: "INR", rupees: "INR", yen: "JPY", yuan: "CNY", rs: "INR" })
    readonly property var codes: ["AUD", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP", "HKD", "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN", "MYR", "NOK", "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB", "TRY", "USD", "ZAR"]
    function code(s: string): string { const k = s.toLowerCase(), c = signs[k] ?? s.toUpperCase(); return codes.includes(c) ? c : ""; }
    // "100 usd to inr", "$20 in euros", "usd inr"
    function money(q: string): var {
        const m = q.trim().match(/^([\d,.]*)\s*([$€£₹¥₩]|[a-z]{2,7})\s*([\d,.]*)\s*(?:to|in|=|\s)\s*([$€£₹¥₩]|[a-z]{2,7})$/i);
        if (!m) return null;
        const a = code(m[2]), b = code(m[4]), n = parseFloat((m[1] || m[3] || "1").replace(/,/g, ""));
        return a && b && a !== b && isFinite(n) ? { from: a, to: b, n: n } : null;
    }
    property var history: ({})               // "USDINR" → [rates of the last 90 days]
    property string asking: ""
    function rates(a: string, b: string): void {
        const k = a + b;
        if (history[k] || asking === k) return;
        asking = k;
        const d = new Date(Date.now() - 90 * 864e5).toISOString().slice(0, 10);
        rp.command = ["curl", "-fsS", "-m", "8", "https://api.frankfurter.dev/v1/" + d + "..?base=" + a + "&symbols=" + b];
        rp.running = false; rp.running = true;
    }
    Process {
        id: rp
        stdout: StdioCollector {
            onStreamFinished: {
                const k = root.asking; root.asking = "";
                try { const r = JSON.parse(text), b = k.slice(3); const h = Object.assign({}, root.history); h[k] = Object.keys(r.rates).sort().map(d => r.rates[d][b]); root.history = h; stale.restart(); } catch (e) {}
            }
        }
    }
    Timer { id: stale; interval: 6 * 3600e3; onTriggered: root.history = ({}) }

    // ── read aloud ──
    property bool speaking: false
    Process { id: voice; stdinEnabled: true; property string what: ""; onStarted: { write(what); stdinEnabled = false; } onExited: { root.speaking = false; stdinEnabled = true; } }
    function say(t: string): void {
        if (speaking) { hush(); return; }
        if (!t.trim()) return;
        const venv = Quickshell.env("HOME") + "/.local/share/macos-rice/voice/bin/python";
        voice.what = t; voice.command = ["sh", "-c", 'p="$1"; [ -x "$p" ] || p=python3; exec "$p" -I "$2" say "$3"', "say", venv, tool, String(Prefs.voiceRate)];
        voice.running = true; speaking = true;
    }
    function speakSelection(): void { if (speaking) hush(); else sel.running = true; }
    Process {
        id: sel
        command: ["sh", "-c", "timeout 1 wl-paste -p -n -t text 2>/dev/null | head -c 20000"]
        stdout: StdioCollector { onStreamFinished: { if (text.trim()) root.say(text); else Shell.islandEvent("text_select_start", "Nothing selected", "Select text first", "white"); } }
    }
    function hush(): void { voice.running = false; }
}
