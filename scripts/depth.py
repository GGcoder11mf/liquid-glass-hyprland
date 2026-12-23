#!/usr/bin/env python3
"""Cut the subject out of a wallpaper so the clock can sit behind it (depth effect).

  depth.py IMAGE OUT.png     writes a transparent PNG with only the subject; prints "ok COVERAGE" or "none"

Runs entirely on this computer (IS-Net on the CPU, a couple of seconds, only once per picture).
Prints "none" when the picture has no clear subject; the clock then simply sits on the wallpaper.
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
import onnxruntime as ort

src, out = sys.argv[1], sys.argv[2]
im = Image.open(src); im.seek(0); im = im.convert("RGB")
if max(im.size) > 3840:
    im.thumbnail((3840, 3840), Image.LANCZOS)

opts = ort.SessionOptions()
opts.intra_op_num_threads = max(1, (os.cpu_count() or 4) // 2)     # leave the desktop responsive
s = ort.InferenceSession(os.path.expanduser("~/.local/share/macos-rice/models/isnet.onnx"), opts, providers=["CPUExecutionProvider"])
x = np.asarray(im.resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0 - 0.5
m = s.run(None, {s.get_inputs()[0].name: x.transpose(2, 0, 1)[None]})[0][0, 0]
lo, hi = float(m.min()), float(m.max())
if hi < 0.35:
    print("none"); sys.exit()
m = np.clip((m - lo) / max(hi - lo, 1e-6), 0, 1)
m = np.clip((m - 0.12) / 0.76, 0, 1)                                # drop haze, firm up the edge
cover = float((m > 0.5).mean()); unsure = float(((m > 0.15) & (m < 0.85)).mean())
if cover < 0.004 or cover > 0.72 or unsure > 0.85 * max(cover, 0.02):
    print("none", round(cover, 3), round(unsure, 3)); sys.exit()
a = Image.fromarray((m * 255).astype("uint8")).resize(im.size, Image.LANCZOS)
im.putalpha(a)
os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
im.save(out + ".tmp", "PNG", compress_level=3); os.replace(out + ".tmp", out)
print("ok", round(cover, 3), round(unsure, 3))
