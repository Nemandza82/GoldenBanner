"""Labeled direction template with chosen rows (like tools/art/make_template.py, any row list).
Usage: python art/v4/template_rows.py <frames_dir> <anim> <out.png> <DIR,DIR,...> [zoom] [frames]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
LABELS = {"S": "SOUTH (toward viewer)", "SE": "SOUTH-EAST (down-right)", "E": "EAST (right)",
          "NE": "NORTH-EAST (up-right)", "N": "NORTH (away from viewer)", "NW": "NORTH-WEST (up-left)",
          "W": "WEST (left)", "SW": "SOUTH-WEST (down-left)"}
src, anim, out, dirs = Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4].split(",")
zoom = int(sys.argv[5]) if len(sys.argv) > 5 else 4
nf = int(sys.argv[6]) if len(sys.argv) > 6 else 4
first = Image.open(next(src.glob(f"{anim}_*_0.png")))
cw, ch = first.width * zoom, first.height * zoom
label_w, gap = 330, 30
img = Image.new("RGB", (label_w + nf * (cw + gap), len(dirs) * (ch + gap) + gap), (0, 255, 0))
d = ImageDraw.Draw(img)
font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 26)
for r, dn in enumerate(dirs):
    y = gap + r * (ch + gap)
    d.text((14, y + ch // 2 - 14), LABELS[dn], fill=(0, 0, 0), font=font)
    files = sorted(src.glob(f"{anim}_{dn}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    flip = False
    if not files:
        m = {"W": "E", "NW": "NE", "SW": "SE", "NE": "NW", "SE": "SW", "E": "W"}[dn]
        files = sorted(src.glob(f"{anim}_{m}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1])); flip = True
    for c in range(nf):
        f = Image.open(files[min(c, len(files) - 1)]).convert("RGBA").resize((cw, ch), Image.NEAREST)
        if flip: f = f.transpose(Image.FLIP_LEFT_RIGHT)
        img.paste(f, (label_w + c * (cw + gap), y), f)
img.save(out)
print(img.size, out)
