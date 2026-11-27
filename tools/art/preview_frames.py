"""Contact sheet of exported unit frames: one row per animation+direction.
Usage: python tools/art/preview_frames.py <frames_dir> <out.png> [zoom]
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw

src, out = Path(sys.argv[1]), sys.argv[2]
zoom = int(sys.argv[3]) if len(sys.argv) > 3 else 2
rows: dict[str, list[tuple[int, Path]]] = defaultdict(list)
for p in src.glob("*.png"):
    m = re.match(r"(.+)_(\d+)$", p.stem)
    if m:
        rows[m.group(1)].append((int(m.group(2)), p))
names = sorted(rows)
first = Image.open(rows[names[0]][0][1])
cw, ch = first.width * zoom, first.height * zoom
cols = max(len(v) for v in rows.values())
sheet = Image.new("RGB", (90 + cols * (cw + 4), len(names) * (ch + 4)), (58, 54, 48))
d = ImageDraw.Draw(sheet)
for r, name in enumerate(names):
    y = r * (ch + 4)
    d.text((4, y + ch // 2 - 6), name, fill=(255, 230, 120))
    for c, (_, p) in enumerate(sorted(rows[name])):
        im = Image.open(p).convert("RGBA").resize((cw, ch), Image.NEAREST)
        sheet.paste(im, (90 + c * (cw + 4), y), im)
sheet.save(out)
print(f"{len(names)} rows -> {out}")
