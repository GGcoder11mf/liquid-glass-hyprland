pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every emoji and the common symbols, with the words they are found by (shell/data/emoji.json, made from Unicode's own lists).
// Read when first needed.
Singleton {
    id: root
    property var data: null
    readonly property var icons: ["mood", "waving_hand", "pets", "restaurant", "flight", "sports_soccer", "lightbulb", "favorite", "flag"]
    readonly property var names: ["Smileys", "People", "Animals & Nature", "Food & Drink", "Travel & Places", "Activities", "Objects", "Symbols", "Flags"]
    function need(): void { if (!data) f.path = Quickshell.shellPath("data/emoji.json"); }
    FileView { id: f; printErrors: false; onLoaded: { try { root.data = JSON.parse(text()); } catch (e) { console.warn("emoji.json: " + e); } } }

    readonly property var tones: ["", "🏻", "🏼", "🏽", "🏾", "🏿"]
    // the skin tone goes behind the first character, in place of a "draw as picture" mark
    function toned(e: var, tone: string): string { if (!tone || !e[4]) return e[0]; const c = Array.from(e[0]); return c[0] + tone + (c[1] === "\ufe0f" ? c.slice(2) : c.slice(1)).join(""); }
    function use(s: string): void { Prefs.emojiRecent = [s, ...Prefs.emojiRecent.filter(x => x !== s)].slice(0, 27); }
    function search(q: string, max: int): var {
        need();
        const w = q.trim().toLowerCase().split(/\s+/).filter(x => x);
        if (!data || !w.length) return [];
        const a = [], b = [], c = [];
        for (const e of data.emoji) {
            const words = e[1].toLowerCase().split(/[\s:,-]+/);
            if (w.every(x => words.includes(x))) a.push(e);
            else if (w.every(x => words.some(y => y.startsWith(x)))) b.push(e);
            else if (w.every(x => e[3].split(" ").some(y => y.startsWith(x)) || words.some(y => y.startsWith(x)))) c.push(e);
        }
        const s = [];
        for (const g of data.symbols) for (const x of g.list) if (x[0] === q.trim() || w.every(y => (x[1] + " " + g.group.toLowerCase()).split(" ").some(z => z.startsWith(y)))) s.push([x[0], x[1], -1, "", 0]);
        return a.sort((x, y) => x[1].length - y[1].length).concat(b, c, s).slice(0, max);
    }
}
