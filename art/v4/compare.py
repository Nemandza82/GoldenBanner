"""Comparison sheet: lineup (walk S) + per-unit row of poses, at zoom 1 and 2, on a dusk-ground color.
Usage: python art/v4/compare.py <out_dir>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
out = Path(sys.argv[1])
UNITS = [("warrior", "assets/units/warrior"), ("rogue (old)", "art/v3/rogue-old-frames"),
         ("rogue (new)", "assets/units/rogue"), ("ranger", "assets/units/ranger"), ("wolf", "assets/units/wolf"),
         ("bandit", "assets/units/bandit"), ("cave_troll", "assets/units/cave_troll"),
         ("skeleton", "assets/units/skeleton"), ("wraith", "assets/units/wraith")]
MIR = {"W": "E", "NW": "NE", "SW": "SE"}
def frame(d, anim, dr, i):
    p = Path(d) / f"{anim}_{dr}_{i}.png"
    if p.exists(): return Image.open(p).convert("RGBA")
    if dr in MIR:
        q = Path(d) / f"{anim}_{MIR[dr]}_{i}.png"
        if q.exists(): return Image.open(q).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    return None
POSES = [("walk", "S", 0), ("walk", "SE", 1), ("walk", "E", 0), ("walk", "E", 2), ("walk", "NE", 1), ("walk", "N", 0),
         ("walk", "W", 1), ("attack", "S", 2), ("attack", "E", 0), ("attack", "E", 1), ("attack", "E", 2), ("attack", "E", 3),
         ("attack", "N", 2), ("death", "S", 0), ("death", "S", 1), ("death", "S", 2), ("death", "S", 3)]
BG = (46, 50, 36)
for z in (1, 2):
    colw, rowh, lab = 100 * z, 108 * z, 90
    W = lab + colw * len(POSES); H = rowh * (len(UNITS) + 1) + 20
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img)
    # lineup row: walk S of every unit side by side
    x = lab
    d.text((4, rowh // 2), "lineup", fill=(255, 230, 120))
    for name, path in UNITS:
        f = frame(path, "walk", "S", 0)
        f = f.resize((f.width * z, f.height * z), Image.NEAREST)
        img.paste(f, (x, rowh - 6 * z - f.height), f); x += f.width + 4 * z
    for r, (name, path) in enumerate(UNITS, 1):
        y = r * rowh
        d.text((4, y + rowh // 2), name, fill=(255, 230, 120))
        for c, (a, dr, i) in enumerate(POSES):
            f = frame(path, a, dr, i)
            if f is None:
                for alt in ("SE", "E", "S", "N", "NE"):
                    f = frame(path, a, alt, i) or frame(path, a, alt, 0)
                    if f: break
            if f is None: continue
            f = f.resize((f.width * z, f.height * z), Image.NEAREST)
            img.paste(f, (lab + c * colw + (colw - f.width) // 2, y + rowh - 4 * z - f.height), f)
    for c, (a, dr, i) in enumerate(POSES):
        d.text((lab + c * colw + 4, H - 16), f"{a} {dr}{i}", fill=(200, 200, 200))
    img.save(out / f"compare_{z}x.png"); print(img.size, out / f"compare_{z}x.png")
