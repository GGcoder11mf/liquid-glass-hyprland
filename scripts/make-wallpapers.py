#!/usr/bin/env python3
"""Render the rice's own wallpapers: layered translucent 'glass hills' (light + dark pair).
Pure numpy, original artwork. Usage: make-wallpapers.py <outdir> [width height]"""
import sys, numpy as np
from PIL import Image

out = sys.argv[1]
W, H = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (3840, 2160)
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = x / W, y / H

def smooth(e0, e1, t):
    t = np.clip((t - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def hexc(h):
    h = h.lstrip('#'); return np.array([int(h[i:i+2], 16) / 255 for i in (0, 2, 4)], np.float32)

def render(sky_top, sky_bot, layers, glow, rim_alpha, name):
    img = (hexc(sky_top)[None, None] * (1 - v[..., None]) + hexc(sky_bot)[None, None] * v[..., None])
    # soft sun glow
    gx, gy, gr, gc, ga = glow
    d = np.sqrt(((u - gx) * W / H) ** 2 + (v - gy) ** 2)
    img += hexc(gc)[None, None] * (ga * np.exp(-(d / gr) ** 2))[..., None]
    for (base, waves, top, bot, alpha) in layers:
        edge = base + sum(a * np.sin(2 * np.pi * (f * u + p)) for a, f, p in waves)
        dist = (v - edge) * H                      # px below the ridge
        inside = smooth(-1.2, 1.2, dist)           # AA ridge
        depth = np.clip(dist / (H * 0.45), 0, 1)
        col = hexc(top)[None, None] * (1 - depth[..., None]) + hexc(bot)[None, None] * depth[..., None]
        a = (inside * alpha)[..., None]
        img = img * (1 - a) + col * a
        # glassy rim light along the ridge + a soft inner glow under it
        rim = np.exp(-(dist / 2.2) ** 2) * rim_alpha + np.exp(-np.maximum(dist, 0) / 60) * inside * rim_alpha * 0.35
        img = img + rim[..., None] * (1 - img) * 0.9
    # vignette + fine grain (kills banding)
    vig = 1 - 0.22 * (((u - 0.5) * 1.3) ** 2 + ((v - 0.45) * 1.1) ** 2)
    img *= vig[..., None]
    rng = np.random.default_rng(7)
    img += (rng.random((H, W, 1), dtype=np.float32) - 0.5) / 255 * 1.6
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{out}/{name}.png", optimize=True)

w = lambda *t: list(zip(t[0::3], t[1::3], t[2::3]))
render("#0b1030", "#1b0f2e",
       [(0.50, w(0.05, 0.55, 0.10, 0.025, 1.4, 0.6), "#2b3d8f", "#140f3a", 0.92),
        (0.60, w(0.06, 0.45, 0.55, 0.020, 1.9, 0.2), "#5b3fa8", "#1d1245", 0.90),
        (0.70, w(0.05, 0.60, 0.85, 0.018, 2.3, 0.4), "#c0538e", "#3a1446", 0.88),
        (0.80, w(0.045, 0.50, 0.30, 0.015, 2.8, 0.9), "#f08a5d", "#5a1d3c", 0.90),
        (0.90, w(0.035, 0.70, 0.65, 0.012, 3.1, 0.1), "#2a1a5e", "#0c0820", 0.95)],
       (0.70, 0.36, 0.38, "#7a5cff", 0.55), 0.22, "dark")
render("#9fc3f7", "#fbe0ea",
       [(0.50, w(0.05, 0.55, 0.10, 0.025, 1.4, 0.6), "#8fb6ff", "#6d8fe6", 0.85),
        (0.60, w(0.06, 0.45, 0.55, 0.020, 1.9, 0.2), "#a99bff", "#7f6fe0", 0.82),
        (0.70, w(0.05, 0.60, 0.85, 0.018, 2.3, 0.4), "#ff9cc8", "#d1709f", 0.80),
        (0.80, w(0.045, 0.50, 0.30, 0.015, 2.8, 0.9), "#ffc08a", "#f08a6a", 0.85),
        (0.90, w(0.035, 0.70, 0.65, 0.012, 3.1, 0.1), "#7f8cff", "#5560d8", 0.90)],
       (0.70, 0.30, 0.42, "#fff3e6", 0.26), 0.35, "light")
print("ok")
