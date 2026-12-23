// runs in Ripple's own world: pages can neither see nor call any of this
(() => {
    if (window !== window.top || !window.qt?.webChannelTransport || typeof QWebChannel === "undefined") return;
    const look = new CSSStyleSheet(); look.replaceSync('@layer ripple{::-webkit-scrollbar{width:12px;height:12px;background:transparent}::-webkit-scrollbar-thumb{background:rgba(128,128,132,.55);border-radius:8px;border:3px solid transparent;background-clip:padding-box}::-webkit-scrollbar-thumb:hover{background:rgba(128,128,132,.85);background-clip:padding-box;border-width:2px}::-webkit-scrollbar-corner{background:transparent}}'); document.adoptedStyleSheets = [...document.adoptedStyleSheets, look];
    new QWebChannel(qt.webChannelTransport, ch => {
        const rip = window.__rip = ch.objects.rip, seen = new Set(), sheet = new CSSStyleSheet();
        document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
        const hide = l => { for (const s of l) try { sheet.insertRule(s + "{display:none!important}", sheet.cssRules.length); } catch (e) {} };
        rip.names([], hide);
        let queue = [], busy = false;
        const flush = () => {
            busy = false;
            const names = [];
            const add = n => { if (!seen.has(n)) { seen.add(n); names.push(n); } };
            for (const root of queue) {
                if (!root.isConnected) continue;
                const each = e => { if (e.id) add("#" + e.id); if (e.classList) for (const c of e.classList) add("." + c); };
                each(root); for (const e of root.querySelectorAll?.("[id],[class]") ?? []) each(e);
            }
            queue = [];
            if (names.length) rip.names(names, hide);
            login();
        };
        const later = n => { queue.push(n); if (!busy) { busy = true; (window.requestIdleCallback ?? setTimeout)(flush, { timeout: 600 }); } };
        let told = false;
        const login = () => { if (!told && document.querySelector("input[type=password]")) { told = true; rip.hasLogin(); } };
        const start = () => { later(document.documentElement); new MutationObserver(ms => { for (const m of ms) for (const n of m.addedNodes) if (n.nodeType === 1) later(n); }).observe(document.documentElement, { childList: true, subtree: true }); };
        document.documentElement ? start() : addEventListener("DOMContentLoaded", start);
        const grab = () => {
            const p = [...document.querySelectorAll("input[type=password]")].find(x => x.value);
            if (!p) return;
            const all = [...(p.form ?? document).querySelectorAll("input")], i = all.indexOf(p);
            const u = all.slice(0, i).reverse().find(x => /^(text|email|tel|)$/.test(x.type) && x.value);
            rip.login(u?.value ?? "", p.value);
        };
        addEventListener("submit", grab, true);
        addEventListener("keydown", e => { if (e.key === "Enter" && e.target?.type === "password") grab(); }, true);
        addEventListener("click", e => { if (e.isTrusted && e.target?.closest?.("button,input[type=submit],[role=button]")) grab(); }, true);
    });
})();
