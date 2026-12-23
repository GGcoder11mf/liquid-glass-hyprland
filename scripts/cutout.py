#!/usr/bin/env python3
"""cutout.py IMAGE OUT.png — the picture's subject on a transparent background (IS-Net, on this computer only)."""
import os, sys
import numpy as np
from PIL import Image, ImageOps
import onnxruntime as ort
im = Image.open(sys.argv[1]); im.seek(0); im = ImageOps.exif_transpose(im).convert("RGB")
o = ort.SessionOptions(); o.intra_op_num_threads = max(1, (os.cpu_count() or 4) // 2)
s = ort.InferenceSession(os.path.expanduser("~/.local/share/macos-rice/models/isnet.onnx"), o, providers=["CPUExecutionProvider"])
x = np.asarray(im.resize((1024, 1024), Image.LANCZOS), np.float32) / 255 - 0.5
m = s.run(None, {s.get_inputs()[0].name: x.transpose(2, 0, 1)[None]})[0][0, 0]
if float(m.max()) < 0.35: sys.exit("There’s no clear subject in this picture")
m = np.clip(((m - m.min()) / max(float(m.max() - m.min()), 1e-6) - 0.08) / 0.84, 0, 1)
im.putalpha(Image.fromarray((m * 255).astype(np.uint8)).resize(im.size, Image.LANCZOS)); im.save(sys.argv[2])
