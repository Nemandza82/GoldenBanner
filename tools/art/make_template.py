"""Build a clean direction template (8 labeled rows on green) from exported frames.
Used as layout/pose reference so the image model keeps the directions right.

Usage: python tools/art/make_template.py <frames_dir> <anim> <out.png> [--zoom 3] [--frames 4]
Rows (top to bottom): S, SE, E, NE, N, NW, W, SW. Rows with fewer frames repeat the last one.
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
LABELS = {"S": "SOUTH (toward viewer)", "SE": "SOUTH-EAST (down-right)", "E": "EAST (right)",
          "NE": "NORTH-EAST (up-right)", "N": "NORTH (away from viewer)", "NW": "NORTH-WEST (up-left)",
          "W": "WEST (left)", "SW": "SOUTH-WEST (down-left)"}

ap = argparse.ArgumentParser()
ap.add_argument("frames_dir")
ap.add_argument("anim")
ap.add_argument("out")
ap.add_argument("--zoom", type=int, default=3)
ap.add_argument("--frames", type=int, default=4)
a = ap.parse_args()

src = Path(a.frames_dir)
first = Image.open(next(src.glob(f"{a.anim}_S_0.png")))
cw, ch = first.width * a.zoom, first.height * a.zoom
label_w, gap = 330, 24
W = label_w + a.frames * (cw + gap)
H = len(DIRS) * (ch + gap) + gap
img = Image.new("RGB", (W, H), (0, 255, 0))
d = ImageDraw.Draw(img)
font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 26)
for r, dname in enumerate(DIRS):
    y = gap + r * (ch + gap)
    d.text((14, y + ch // 2 - 14), LABELS[dname], fill=(0, 0, 0), font=font)
    files = sorted(src.glob(f"{a.anim}_{dname}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    for c in range(a.frames):
        f = Image.open(files[min(c, len(files) - 1)]).convert("RGBA")
        f = f.resize((cw, ch), Image.NEAREST)
        img.paste(f, (label_w + c * (cw + gap), y), f)
img.save(a.out)
print(f"{W}x{H} -> {a.out}")
