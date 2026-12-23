.pragma library
// snippets run on demand
function fill(user, pass) {
    return `(() => { const p = [...document.querySelectorAll("input[type=password]")].find(x => x.offsetParent); if (!p) return false;
      const all = [...(p.form ?? document).querySelectorAll("input")], u = all.slice(0, all.indexOf(p)).reverse().find(x => /^(text|email|tel|)$/.test(x.type) && x.offsetParent);
      const set = (e, v) => { Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set.call(e, v); e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); };
      if (u && ${JSON.stringify(user)}) set(u, ${JSON.stringify(user)}); set(p, ${JSON.stringify(pass)}); return true; })()`;
}
const reader = `(() => {
  const score = new Map(), clean = document.body.cloneNode(true);
  clean.querySelectorAll("script,style,noscript,nav,aside,footer,form,iframe,button,input,select,textarea,svg,[hidden],[aria-hidden=true],[role=navigation],[role=complementary]").forEach(e => e.remove());
  for (const p of clean.querySelectorAll("p,pre,blockquote,li")) { const n = p.innerText?.trim().length ?? p.textContent.trim().length; if (n < 40) continue; let e = p.parentElement, k = 1; for (let i = 0; e && i < 4; i++, e = e.parentElement, k /= 2) score.set(e, (score.get(e) ?? 0) + n * k); }
  let best = clean.querySelector("article") ?? null, top = best ? best.textContent.trim().length * 0.8 : 0;
  for (const [e, s] of score) { const links = [...e.querySelectorAll("a")].reduce((a, x) => a + x.textContent.length, 0), v = s * (1 - Math.min(1, links / (e.textContent.length || 1))); if (v > top) { top = v; best = e; } }
  if (!best || best.textContent.trim().length < 400) return null;
  const ok = new Set("P,H1,H2,H3,H4,H5,H6,UL,OL,LI,BLOCKQUOTE,PRE,CODE,EM,STRONG,B,I,A,IMG,FIGURE,FIGCAPTION,TABLE,THEAD,TBODY,TR,TD,TH,BR,HR,SUB,SUP,DL,DT,DD".split(","));
  const esc = s => s.replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
  const walk = n => { if (n.nodeType === 3) return esc(n.data); if (n.nodeType !== 1) return ""; const t = n.tagName, inner = [...n.childNodes].map(walk).join("");
    if (!ok.has(t)) return inner; if (t === "IMG") { const s = n.currentSrc || n.src || n.dataset.src; return s && /^https?:/.test(s) ? '<img src="' + esc(s) + '">' : ""; }
    if (t === "A") return /^https?:/.test(n.href) ? '<a href="' + esc(n.href) + '">' + inner + "</a>" : inner; if (t === "BR" || t === "HR") return "<" + t + ">"; return inner.trim() ? "<" + t + ">" + inner + "</" + t + ">" : ""; };
  const m = s => document.querySelector(s)?.content ?? "";
  return { title: m('meta[property="og:title"]') || document.title, by: m('meta[name=author]'), site: m('meta[property="og:site_name"]') || location.hostname, minutes: Math.max(1, Math.round(best.textContent.split(/\\s+/).length / 220)), html: walk(best) };
})()`;
function page(d, dark, size, serif) {
    const e = s => (s ?? "").replace(/[&<>]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" })[c]);
    return `<!doctype html><meta charset=utf-8><meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src https: http:; style-src 'unsafe-inline'"><title>${e(d.title)}</title><style>@layer ripple{::-webkit-scrollbar{width:12px;height:12px;background:transparent}::-webkit-scrollbar-thumb{background:rgba(128,128,132,.55);border-radius:8px;border:3px solid transparent;background-clip:padding-box}::-webkit-scrollbar-thumb:hover{background:rgba(128,128,132,.85);background-clip:padding-box;border-width:2px}::-webkit-scrollbar-corner{background:transparent}}
      :root{color-scheme:${dark ? "dark" : "light"}} body{margin:0;background:${dark ? "#1b1b1e" : "#fbfbf9"};color:${dark ? "#dededf" : "#202022"};font:${size}px/1.65 ${serif ? "Georgia,'Noto Serif',serif" : "'Inter Variable',Inter,sans-serif"}}
      main{max-width:680px;margin:0 auto;padding:56px 28px 120px} h1.t{font-size:1.95em;line-height:1.2;margin:.2em 0 .3em;letter-spacing:-.02em} .m{opacity:.55;font-size:.78em;margin-bottom:2.2em} img{max-width:100%;height:auto;border-radius:10px} a{color:${dark ? "#64a8ff" : "#0a62d0"};text-decoration:none} a:hover{text-decoration:underline}
      pre{overflow:auto;padding:14px;border-radius:10px;background:${dark ? "#28282c" : "#efefec"};font-size:.85em} blockquote{margin:1.2em 0;padding-left:18px;border-left:3px solid ${dark ? "#4a4a50" : "#cfcfca"};opacity:.85} table{border-collapse:collapse} td,th{border:1px solid ${dark ? "#444" : "#ccc"};padding:6px 10px}</style>
      <main><div class=m style="margin:0">${e(d.site)}</div><h1 class=t>${e(d.title)}</h1><div class=m>${d.by ? e(d.by) + " · " : ""}${d.minutes} min read</div>${d.html}</main>`;
}
const popVideo = `(() => { const v = [...document.querySelectorAll("video")].sort((a, b) => b.offsetWidth * b.offsetHeight - a.offsetWidth * a.offsetHeight)[0]; if (!v) return 0;
  const s = document.createElement("style"); s.id = "ripple-pip"; s.textContent = "html,body{overflow:hidden!important} .ripple-pip{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;z-index:2147483647!important;background:#000!important;object-fit:contain!important;transform:none!important;margin:0!important;left:0!important;top:0!important} .ripple-up{transform:none!important;filter:none!important;contain:none!important;z-index:2147483647!important;will-change:auto!important;perspective:none!important}";
  document.head.append(s); v.classList.add("ripple-pip"); for (let e = v.parentElement; e && e !== document.body; e = e.parentElement) e.classList.add("ripple-up"); return v.videoWidth / (v.videoHeight || 1) || 16 / 9; })()`;
const unpopVideo = `document.getElementById("ripple-pip")?.remove(); document.querySelectorAll(".ripple-pip,.ripple-up").forEach(e => e.classList.remove("ripple-pip", "ripple-up"));`;

// pick an element: outline what is under the pointer, click hides it and remembers a selector
var zap = `(() => {
    if (window.__zap) return; window.__zap = 1;
    const o = document.createElement("div"); o.style.cssText = "position:fixed;z-index:2147483647;pointer-events:none;border:2px solid #ff453a;background:rgba(255,69,58,.18);border-radius:6px;transition:all .08s"; document.documentElement.append(o);
    let el = null;
    const move = e => { const x = document.elementFromPoint(e.clientX, e.clientY); if (!x || x === document.documentElement || x === document.body) return; el = x; const r = x.getBoundingClientRect(); Object.assign(o.style, { left: r.left - 2 + "px", top: r.top - 2 + "px", width: r.width + "px", height: r.height + "px" }); };
    const path = x => {
        const one = s => { try { return document.querySelectorAll(s).length === 1; } catch (e) { return false; } }, out = [];
        for (let n = x; n && n !== document.body && n !== document.documentElement; n = n.parentElement) {
            if (n.id && !/[0-9]{3,}/.test(n.id) && one("#" + CSS.escape(n.id))) { out.unshift("#" + CSS.escape(n.id)); break; }
            const c = [...n.classList].filter(k => k.length < 32 && !/[0-9]{3,}/.test(k)).slice(0, 3).map(k => "." + CSS.escape(k)).join("");
            const same = [...(n.parentElement?.children ?? [])].filter(k => k.tagName === n.tagName);
            out.unshift(n.tagName.toLowerCase() + c + (same.length > 1 ? ":nth-of-type(" + (same.indexOf(n) + 1) + ")" : ""));
            if (one(out.join(" > "))) break;
        }
        return out.join(" > ");
    };
    const end = () => { o.remove(); delete window.__zap; for (const [k, f] of all) removeEventListener(k, f, true); };
    const stop = e => { e.preventDefault(); e.stopImmediatePropagation(); };
    const all = [["mousemove", move], ["mousedown", stop], ["mouseup", stop], ["click", e => { stop(e); if (!el) move(e); const s = el && path(el); if (s) { el.style.setProperty("display", "none", "important"); window.__rip?.zapped(s); } end(); }], ["keydown", e => { if (e.key === "Escape") { stop(e); end(); } }]];
    for (const [k, f] of all) addEventListener(k, f, true);
})()`;
