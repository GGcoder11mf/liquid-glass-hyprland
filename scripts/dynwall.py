#!/usr/bin/env python3
"""Unpack a dynamic wallpaper into {"frames": [{"file", "hour"}], "light": i, "dark": j} (JSON on stdout).

  dynwall.py FILE.heic|FOLDER CACHEDIR

FILE.heic  Apple dynamic desktop: h24 (times), solar (sun positions) or apr (light/dark) metadata is honoured.
FOLDER     pictures named by hour (06.jpg, 6-30.png, 18:00.webp) or just numbered: spread over the day.
"""
import base64, glob, hashlib, json, os, plistlib, re, subprocess, sys

src, cache = sys.argv[1], sys.argv[2]
IMG = (".jpg", ".jpeg", ".png", ".webp")

def spread(files):
    n = len(files)
    return [{"file": f, "hour": round(24 * i / n, 3)} for i, f in enumerate(files)]

if os.path.isdir(src):
    files = sorted(f for f in glob.glob(os.path.join(glob.escape(src), "*")) if f.lower().endswith(IMG))
    out, timed = [], True
    for f in files:
        m = re.fullmatch(r"(\d{1,2})(?:[-_:h.](\d{2}))?", os.path.splitext(os.path.basename(f))[0])
        if not m or int(m[1]) > 23: timed = False; break
        out.append({"file": f, "hour": int(m[1]) + int(m[2] or 0) / 60})
    frames = sorted(out, key=lambda x: x["hour"]) if timed and out else spread(files)
    print(json.dumps({"frames": frames})); sys.exit()

st = os.stat(src)
d = os.path.join(cache, hashlib.sha1(f"{src}:{st.st_mtime_ns}".encode()).hexdigest()[:16])
man = os.path.join(d, "manifest.json")
if os.path.exists(man):
    print(open(man).read()); sys.exit()
os.makedirs(d, exist_ok=True)
subprocess.run(["magick", src, "-quality", "95", os.path.join(d, "f%03d.jpg")], check=True)
files = sorted(glob.glob(os.path.join(d, "f*.jpg")))
res, raw = {"frames": spread(files)}, open(src, "rb").read()

def meta(key):
    m = re.search(rb"apple_desktop:" + key + rb"[=>\"'\s]+([A-Za-z0-9+/=\s]+)", raw)
    return plistlib.loads(base64.b64decode(re.sub(rb"\s", b"", m[1]))) if m else None
try:
    if h := meta(b"h24"):
        res["frames"] = sorted(({"file": files[t["i"]], "hour": t["t"] * 24} for t in h["ti"]), key=lambda x: x["hour"])
    elif s := meta(b"solar"):
        def hour(p):       # azimuth sweeps east (90, about 6:00) -> south (180, noon) -> west (270, about 18:00)
            return (p["z"] % 360) / 15
        res["frames"] = sorted(({"file": files[p["i"]], "hour": hour(p)} for p in s["si"]), key=lambda x: x["hour"])
    a = (h or s or {}).get("ap") if (h or s) else meta(b"apr")
    if a: res["light"], res["dark"] = files[a["l"]], files[a["d"]]
except Exception as e:
    print("metadata ignored:", e, file=sys.stderr)
open(man, "w").write(json.dumps(res)); print(json.dumps(res))
