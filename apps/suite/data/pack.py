#!/usr/bin/env python3
"""Packs Natural Earth outlines (public domain, naturalearthdata.com) for the maps in Weather.
  pack.py countries.geojson places.geojson lakes.geojson OUT
OUT: big-endian, zlib: rings [n, then n × (lon, lat) in 1/1000 degree, first absolute, then differences], lakes the same way, places as text."""
import json, struct, sys, zlib
def thin(p, tol):
    if len(p) < 5: return p
    keep = [False] * len(p); keep[0] = keep[-1] = True; far = max(range(len(p)), key=lambda i: (p[i][0]-p[0][0])**2 + (p[i][1]-p[0][1])**2); keep[far] = True
    st = [(0, far), (far, len(p) - 1)]
    while st:
        a, b = st.pop()
        if b - a < 2: continue
        (x1, y1), (x2, y2) = p[a], p[b]; dx, dy = x2 - x1, y2 - y1; L = dx*dx + dy*dy; best = 0; k = -1
        for i in range(a + 1, b):
            x, y = p[i]; t = max(0, min(1, ((x-x1)*dx + (y-y1)*dy) / L)) if L else 0; d = (x-x1-t*dx)**2 + (y-y1-t*dy)**2
            if d > best: best, k = d, i
        if best > tol * tol: keep[k] = True; st += [(a, k), (k, b)]
    return [q for q, f in zip(p, keep) if f]
def rings(f, tol, least):
    out = b""; n = pts = 0
    for ft in json.load(open(f))["features"]:
        g = ft["geometry"]
        if not g: continue
        for poly in ([g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]):
            for ring in poly:
                p = [(c[0], c[1]) for c in ring]
                if max(q[0] for q in p) - min(q[0] for q in p) < least and max(q[1] for q in p) - min(q[1] for q in p) < least: continue
                p = [(round(x * 1000), round(y * 1000)) for x, y in thin(p, tol)]
                if len(p) < 4: continue
                out += struct.pack(">I", len(p)); px = py = 0
                out += b"".join(struct.pack(">i", x) + struct.pack(">i", y) for x, y in [p[0]])
                px, py = p[0]
                for x, y in p[1:]:
                    dx, dy = x - px, y - py; px, py = x, y
                    out += struct.pack(">hh", dx, dy) if -32000 < dx < 32000 and -32000 < dy < 32000 else struct.pack(">hii", -32768, x, y)
                n += 1; pts += len(p)
    print(n, "rings", pts, "points", file=sys.stderr); return struct.pack(">I", n) + out
a = rings(sys.argv[1], 0.008, 0.03); b = rings(sys.argv[3], 0.02, 0.25)
places = sorted((p["properties"] for p in json.load(open(sys.argv[2]))["features"]), key=lambda q: (q["scalerank"], -q["pop_max"]))
t = "\n".join(f'{q["name"]}\t{q["latitude"]:.3f}\t{q["longitude"]:.3f}\t{q["scalerank"]}' for q in places).encode()
raw = a + b + t; z = zlib.compress(raw, 9); open(sys.argv[4], "wb").write(struct.pack(">I", len(raw)) + z); print(len(raw), "->", len(z), file=sys.stderr)
