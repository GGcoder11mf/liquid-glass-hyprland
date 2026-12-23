#!/usr/bin/env python3
"""What the rice's own app widgets show (shell/data/widgets/*.json call this). One JSON object; the format is in README, "Widgets from apps"."""
import html, json, os, re, sqlite3, subprocess, sys, time, urllib.parse
H = os.path.expanduser("~"); S = os.environ.get("MACOS_STATE") or H + "/.local/state/macos"
def ago(t):
    d = time.time() - t; return "Just now" if d < 90 else f"{int(d // 60)} min ago" if d < 3600 else f"{int(d // 3600)} h ago" if d < 86400 else "Yesterday" if d < 172800 else time.strftime("%-d %b", time.localtime(t))
def size(b): return f"{b / 1e9:.1f} GB" if b >= 1e9 else f"{b / 1e6:.0f} MB" if b >= 1e6 else f"{max(1, b / 1e3):.0f} kB"
def sym(p):
    e = os.path.splitext(p)[1].lower()
    return "folder" if os.path.isdir(p) else "image" if e in (".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg", ".avif", ".heic") else "movie" if e in (".mp4", ".mkv", ".webm", ".mov") else "music_note" if e in (".mp3", ".flac", ".ogg", ".m4a", ".wav", ".opus") else "picture_as_pdf" if e == ".pdf" else "folder_zip" if e in (".zip", ".gz", ".xz", ".zst", ".7z", ".rar") else "terminal" if e in (".sh", ".py", ".js", ".cpp", ".qml") else "description"
def row(p, note): return {"icon": sym(p), "title": os.path.basename(p), "note": note, "open": p}
def recents():
    try: x = open(H + "/.local/share/recently-used.xbel", encoding="utf8").read()
    except OSError: x = ""
    l = []
    for m in re.finditer(r'<bookmark href="file://([^"]+)"[^>]*?modified="([^"]+)"[^>]*?visited="([^"]+)"', x):
        p = urllib.parse.unquote(html.unescape(m[1])); t = max(time.mktime(time.strptime(v[:19], "%Y-%m-%dT%H:%M:%S")) - time.timezone for v in m.groups()[1:])
        if os.path.isfile(p) and not p.startswith("/tmp"): l.append((t, p))
    return {"rows": [row(p, ago(t)) for t, p in sorted(l, reverse=True)[:9]], "none": "No recent files"}
def downloads():
    try: d = subprocess.run(["xdg-user-dir", "DOWNLOAD"], capture_output=True, text=True).stdout.strip() or H + "/Downloads"
    except OSError: d = H + "/Downloads"
    l = [e for e in os.scandir(d) if not e.name.startswith(".")] if os.path.isdir(d) else []; l.sort(key=lambda e: -e.stat().st_mtime)
    return {"rows": [row(e.path, ("Downloading…" if e.name.endswith((".part", ".crdownload")) else size(e.stat().st_size) if e.is_file() else "Folder")) for e in l[:9]], "none": "Nothing downloaded", "open": d}
def websites():
    f = H + "/.local/share/macos-rice/ripple/history.sqlite"; r = []
    if os.path.exists(f):
        c = sqlite3.connect(f"file:{f}?mode=ro", uri=True, timeout=1); t = [x[0] for x in c.execute("select name from sqlite_master where type='table'")]
        for n in t:
            k = [x[1] for x in c.execute(f"pragma table_info({n})")]
            if "url" in k and "title" in k:
                o = next((x for x in ("visits", "count", "visit_count", "time", "last") if x in k), "rowid"); seen = set()
                for u, ti in c.execute(f"select url, title from {n} order by {o} desc limit 200"):
                    h = urllib.parse.urlparse(u).netloc.removeprefix("www.")
                    if h and h not in seen and u.startswith("http"): seen.add(h); r.append({"icon": "language", "title": ti or h, "note": h, "open": u})
                    if len(r) == 9: break
                break
    return {"rows": r, "none": "Sites you visit in the browser appear here"}
def alarms():
    try: j = json.load(open(S + "/clock.json"))
    except (OSError, ValueError): j = {}
    r = []; now = time.time()
    for t in j.get("timers", []):
        if t.get("end"): m = max(0, t["end"] / 1000 - now); r.append({"icon": "timer", "title": t.get("label") or "Timer", "note": f"{int(m // 60)} min left" if m >= 60 else "Under a minute", "value": 1 - m * 1000 / max(1, t.get("length", 1))})
    for a in sorted(j.get("alarms", []), key=lambda a: (not a.get("on"), a.get("h", 0), a.get("m", 0))):
        d = [int(x) for x in a.get("days", [])]; n = "Every day" if len(d) == 7 else ", ".join(["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][x % 7] for x in d) or "Once"
        r.append({"icon": "alarm", "title": f"{a.get('h', 0):02d}:{a.get('m', 0):02d}" + (f"  {a['label']}" if a.get("label") else ""), "note": n if a.get("on") else "Off", "dim": not a.get("on")})
    return {"rows": r[:9], "none": "No alarms or timers"}
def storage():
    r = []; seen = set()
    for l in open("/proc/mounts"):
        dev, at = l.split()[:2]; at = at.replace("\\040", " ")
        if not dev.startswith("/dev/") or dev in seen or at.startswith(("/boot", "/var/lib", "/snap")): continue
        seen.add(dev); v = os.statvfs(at); t = v.f_blocks * v.f_frsize; f = v.f_bavail * v.f_frsize
        if t > 2e9: r.append({"icon": "hard_drive", "title": "System" if at == "/" else "Home" if at == "/home" else os.path.basename(at), "note": size(f) + " free", "value": 1 - f / t, "open": at})
    return {"rows": r[:9]}
def defs():
    here = os.path.dirname(os.path.abspath(__file__)); out = []; ids = set()
    for d in (os.environ.get("RICE_WIDGETS") or H + "/.local/share/rice/widgets", here + "/../shell/data/widgets"):         # your own first: they may replace one of ours
        for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            if not f.endswith(".json"): continue
            try:
                j = json.load(open(os.path.join(d, f)))
                if not isinstance(j.get("run"), list) or not j.get("name") or f[:-5] in ids: continue
                j["run"] = [str(x).replace("{scripts}", here).replace("{here}", d) for x in j["run"]]; j["id"] = f[:-5]; ids.add(j["id"])
                j["sizes"] = [s for s in j.get("sizes", []) if s in ("s", "m", "l")] or ["s", "m"]; out.append(j)
            except (OSError, ValueError) as e: print(f, e, file=sys.stderr)
    return sorted(out, key=lambda j: j["name"].lower())
print(json.dumps({"defs": defs, "recents": recents, "downloads": downloads, "websites": websites, "alarms": alarms, "storage": storage}[sys.argv[1]]()))
