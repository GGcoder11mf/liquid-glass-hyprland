#!/usr/bin/env python3
"""Make a depth wallpaper out of any picture, so the clock can stand behind part of it.

  depth.py IMAGE OUT.png     writes OUT.png and OUT.json (best cut, best mode, a coarse grid for placing the clock)

OUT.png:  red   = how near each point is (0 far … 255 near), from Depth Anything V2 Small
          green = the main subject with a crisp outline, from IS-Net (black when there is none)
CUT is a good place to cut: everything nearer goes in front of the clock. The shell can move the cut live, because
the shader does the cutting. Runs on this computer only; the models are loaded for this one picture and then gone.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageOps
import onnxruntime as ort

M = os.path.expanduser("~/.local/share/macos-rice/models/")
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src); im.seek(0); im = ImageOps.exif_transpose(im).convert("RGB")
if max(im.size) > 2560: im.thumbnail((2560, 2560), Image.LANCZOS)          # the shell draws the map with the picture's own fit
W, H = im.size

def session(name):
    o = ort.SessionOptions(); o.intra_op_num_threads = max(1, (os.cpu_count() or 4) // 2)      # leave the desktop responsive
    return ort.InferenceSession(M + name, o, providers=["CPUExecutionProvider"])

def box(a, r):                                   # mean over a (2r+1)² window, any r, constant time
    def one(a):
        p = np.pad(a, ((r + 1, r), (0, 0)), "edge").cumsum(0, dtype=np.float64)
        return ((p[2 * r + 1:] - p[:-2 * r - 1]) / (2 * r + 1)).astype(np.float32)
    return one(one(a).T).T

def depth():
    k = 518 / min(W, H); w, h = (max(14, round(v * k / 14) * 14) for v in (W, H))
    x = np.asarray(im.resize((min(w, 1246), min(h, 1246)), Image.BICUBIC), np.float32) / 255
    x = (x - np.float32([.485, .456, .406])) / np.float32([.229, .224, .225])
    s = session("depth-anything-v2-small.onnx")
    d = np.squeeze(s.run(None, {s.get_inputs()[0].name: x.transpose(2, 0, 1)[None]})[0]).astype(np.float32)
    lo, hi = np.percentile(d, [0.5, 99.5]); d = np.clip((d - lo) / max(hi - lo, 1e-6), 0, 1)
    d = np.asarray(Image.fromarray(d).resize((W, H), Image.BICUBIC), np.float32)
    # guided filter: snap the soft depth edges to the picture's own edges
    g = np.asarray(im.convert("L"), np.float32) / 255
    r = max(4, min(W, H) // 90)
    mg, md = box(g, r), box(d, r)
    a = (box(g * d, r) - mg * md) / (box(g * g, r) - mg * mg + 4e-4); b = md - a * mg
    return np.clip(box(a, r) * g + box(b, r), 0, 1)

def subject():
    s = session("isnet.onnx")
    x = np.asarray(im.resize((1024, 1024), Image.LANCZOS), np.float32) / 255 - 0.5
    m = s.run(None, {s.get_inputs()[0].name: x.transpose(2, 0, 1)[None]})[0][0, 0]
    lo, hi = float(m.min()), float(m.max())
    if hi < 0.35: return None
    m = np.clip(((m - lo) / max(hi - lo, 1e-6) - 0.12) / 0.76, 0, 1)
    cover, unsure = float((m > 0.5).mean()), float(((m > 0.15) & (m < 0.85)).mean())
    if cover < 0.004 or cover > 0.72 or unsure > 0.85 * max(cover, 0.02): return None
    return np.asarray(Image.fromarray(m.astype(np.float32)).resize((W, H), Image.LANCZOS), np.float32).clip(0, 1)

def cut(d):
    """The widest gap between near and far (Otsu), among cuts that put a sensible part of the picture in front."""
    h = np.histogram(d, 256, (0, 1))[0] / d.size; w = h.cumsum(); mu = (h * np.arange(256)).cumsum(); t = mu[-1]
    v = (t * w - mu) ** 2 / np.maximum(w * (1 - w), 1e-9)
    front = 1 - w; v[(front < 0.12) | (front > 0.62)] = -1
    # prefer a cut where few pixels lie: a clean edge rather than a line across a slope
    v = v * (1 - 0.5 * np.convolve(h, np.ones(9), "same") / max(np.convolve(h, np.ones(9), "same").max(), 1e-9))
    return (int(v.argmax()) + 0.5) / 256 if v.max() > 0 else 0.5

d = depth(); s = subject() if os.path.exists(M + "isnet.onnx") else None; c = cut(d)
px = np.zeros((H, W, 3), np.uint8); px[..., 0] = (d * 255 + .5).astype(np.uint8)
if s is not None: px[..., 1] = (s * 255 + .5).astype(np.uint8)
c = max(c, 0.08)                                  # below that is haze around the edges of a far sky
near = d > c
both = near if s is None else near | (s > 0.5)
mode = "near" if s is None else "both" if both.mean() < 0.45 else "subject"
GW, GH = 64, 36
def grid(a): return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((GW, GH), Image.BOX)).flatten().tolist()
info = dict(cut=round(c, 3), mode=mode, subject=s is not None, w=W, h=H, gw=GW, gh=GH, depth=grid(d), subj=grid(s) if s is not None else [])
os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
Image.fromarray(px).save(out + ".tmp", "PNG", compress_level=3)
with open(out[:-4] + ".json", "w") as f: json.dump(info, f, separators=(",", ":"))
os.replace(out + ".tmp", out)
print("ok", mode, info["cut"], round(float(both.mean()), 3))
