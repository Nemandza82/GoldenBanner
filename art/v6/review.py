"""Review images for a unit: contact sheet (every anim x dir, labelled), GIF cycling the 8 walk directions
(missing W/NW/SW mirror E/NE/SE like the game) and lineups at 1x and 2x next to warrior, wolf and cave troll.
Usage: python art/v6/review.py <unit> [<unit>...] [--out DIR]"""
import argparse, re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
MIR = {"W": "E", "NW": "NE", "SW": "SE", "NE": "NW", "SE": "SW", "E": "W"}
BG = (52, 58, 40)
ap = argparse.ArgumentParser(); ap.add_argument("units", nargs="+")
ap.add_argument("--out", default="C:/Users/Nemanja/AppData/Local/Temp/claude/43c0984a187d98be/6e39b934-2246-429c-bf32-582065e81e80/scratchpad/units6")
a = ap.parse_args()
font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 14)
def frames(unit, anim, d):
    src = Path("assets/units") / unit
    fs = sorted(src.glob(f"{anim}_{d}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    if fs: return [Image.open(f).convert("RGBA") for f in fs], False
    if d in MIR:
        fs = sorted(src.glob(f"{anim}_{MIR[d]}_*.png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
        if fs: return [Image.open(f).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT) for f in fs], True
    return [], False
for unit in a.units:
    src = Path("assets/units") / unit
    anims = sorted({re.match(r"(.+?)_(S|SE|E|NE|N|NW|W|SW)_\d+$", p.stem).group(1) for p in src.glob("*.png")},
                   key=lambda s: ["walk", "attack", "cast", "death"].index(s) if s in ["walk", "attack", "cast", "death"] else 9)
    rows = []
    for an in anims:
        for d in DIRS:
            fs, m = frames(unit, an, d)
            if fs: rows.append((f"{an} {d}" + (" (mirror)" if m else ""), fs))
    z = 3 if rows[0][1][0].width < 140 else 2
    cw, ch = rows[0][1][0].width * z, rows[0][1][0].height * z
    nf = max(len(f) for _, f in rows)
    img = Image.new("RGB", (150 + nf * (cw + 8), len(rows) * (ch + 6) + 6), BG); dr = ImageDraw.Draw(img)
    for r, (lab, fs) in enumerate(rows):
        y = 6 + r * (ch + 6); dr.text((6, y + ch // 2 - 8), lab, fill=(255, 255, 200), font=font)
        for c, f in enumerate(fs):
            f = f.resize((f.width * z, f.height * z), Image.NEAREST)
            x = 150 + c * (cw + 8); dr.rectangle((x, y, x + f.width - 1, y + f.height - 1), outline=(70, 78, 56))
            img.paste(f, (x, y), f)
    img.save(f"{a.out}/{unit}-contact.png")
    # GIF: walk in each of the 8 directions, 2 cycles each, 3x
    W0 = frames(unit, "walk", "S")[0][0]; gz = 3
    gif = []
    for d in DIRS:
        fs, _ = frames(unit, "walk", d)
        for _ in range(2):
            for f in fs:
                g = Image.new("RGB", (W0.width * gz, W0.height * gz + 20), BG)
                g.paste(f.resize((f.width * gz, f.height * gz), Image.NEAREST), (0, 20), f.resize((f.width * gz, f.height * gz), Image.NEAREST))
                ImageDraw.Draw(g).text((4, 2), f"{unit} walk {d}", fill=(255, 255, 200), font=font); gif.append(g)
    gif[0].save(f"{a.out}/{unit}-walk8.gif", save_all=True, append_images=gif[1:], duration=150, loop=0)
    # lineup
    refs = [Image.open(f"assets/units/{u}/walk_{d}_0.png").convert("RGBA") for u, d in
            [("warrior", "S"), ("warrior", "E"), ("wolf", "E"), ("cave_troll", "S")]]
    own = [frames(unit, "walk", "S")[0][0], frames(unit, "walk", "E")[0][0]]
    for z in (1, 2):
        ims = refs[:2] + own + refs[2:]
        W = sum(i.width for i in ims) * z + 8 * (len(ims) + 1); H = max(i.height for i in ims) * z + 16
        L = Image.new("RGB", (W, H), BG); x = 8
        for i in ims:
            i2 = i.resize((i.width * z, i.height * z), Image.NEAREST); L.paste(i2, (x, H - 8 - i2.height), i2); x += i2.width + 8
        L.save(f"{a.out}/{unit}-lineup-{z}x.png")
    print(unit, anims, len(rows), "rows")
