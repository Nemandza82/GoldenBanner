"""Labelled direction template (grey or colour) from exported frames, one row per listed direction.
Usage: python art/v6/layout.py <frames_dir> <anim> <out.png> <DIR,DIR,..> [--zoom 4] [--frames 4] [--color]
Grey templates show only layout/facing; colour ones are used as design + facing reference."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
LABELS = {"S": "SOUTH (toward viewer)", "SE": "SOUTH-EAST (down-right)", "E": "EAST (right)",
          "NE": "NORTH-EAST (up-right)", "N": "NORTH (away from viewer)", "NW": "NORTH-WEST (up-left)",
          "W": "WEST (left)", "SW": "SOUTH-WEST (down-left)"}
MIR = {"W": "E", "NW": "NE", "SW": "SE", "NE": "NW", "SE": "SW", "E": "W"}
ap = argparse.ArgumentParser(); ap.add_argument("src"); ap.add_argument("anim"); ap.add_argument("out"); ap.add_argument("dirs")
ap.add_argument("--zoom", type=int, default=4); ap.add_argument("--frames", type=int, default=4); ap.add_argument("--color", action="store_true")
ap.add_argument("--gap", type=int, default=0, help="extra horizontal gap between frames (px)")
a = ap.parse_args()
src, dirs = Path(a.src), a.dirs.split(",")
def frames(dn):
    fs = sorted(src.glob(f"{a.anim}_{dn}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    if fs: return fs, False
    return sorted(src.glob(f"{a.anim}_{MIR[dn]}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1])), True
f0 = Image.open(frames(dirs[0])[0][0])
cw, ch = f0.width * a.zoom, f0.height * a.zoom
label_w, gap = 330, 30 + a.gap
img = Image.new("RGB", (label_w + a.frames * (cw + gap), len(dirs) * (ch + 30) + 30), (0, 255, 0))
d = ImageDraw.Draw(img); font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 26)
for r, dn in enumerate(dirs):
    y = 30 + r * (ch + 30)
    d.text((14, y + ch // 2 - 14), LABELS[dn], fill=(0, 0, 0), font=font)
    fs, flip = frames(dn)
    for c in range(a.frames):
        f = Image.open(fs[min(c, len(fs) - 1)]).convert("RGBA").resize((cw, ch), Image.NEAREST)
        if flip: f = f.transpose(Image.FLIP_LEFT_RIGHT)
        if not a.color:
            arr = np.asarray(f).copy(); g = (arr[..., :3].astype(int) @ [299, 587, 114] // 1000)
            g = (g * 0.8 + 30).clip(0, 255).astype(np.uint8); arr[..., 0] = arr[..., 1] = arr[..., 2] = g
            f = Image.fromarray(arr)
        img.paste(f, (label_w + c * (cw + gap), y), f)
img.save(a.out); print(img.size, a.out)
