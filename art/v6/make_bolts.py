"""Hand-placed projectiles for the v6 units (all point east, binary alpha like every sprite):
spirit_bolt.png (12x7, forest spirit: green leaf-light orb with a fading tail), curse_bolt.png (12x7, bog hag:
dark green-black orb with a sickly green rim) and fire_breath.png (wyvern / dragon: a 48x19 flame cone that the game
stretches or repeats along the breath direction; base at the left = the mouth).
Usage: python art/v6/make_bolts.py <out_dir>"""
import os
import sys
from PIL import Image

SPIRIT = ({'.': None, 'd': (28, 62, 24), 'g': (52, 110, 36), 'G': (96, 170, 56), 'l': (160, 220, 96), 'w': (226, 250, 190)}, [
    ".......dgd..",
    "...dgdgGlGd.",
    "dgdgGGlwlwlg",
    ".gdgGlwwwlGd",
    "dgdgGGlwllGg",
    "...dgdgGlGd.",
    ".......dGd..",
])
CURSE = ({'.': None, 'k': (16, 20, 14), 'd': (34, 44, 26), 'g': (70, 104, 34), 'G': (120, 168, 48), 'l': (178, 214, 80)}, [
    "......gGg...",
    "..ggddkkdG..",
    "gGdkkkkkkdGg",
    ".GdkkkddkkdG",
    "gGdkkkkkkdGg",
    "..ggddkkdG..",
    "......gGg...",
])
FIRE_COL = [(92, 30, 18), (150, 44, 20), (214, 96, 28), (246, 150, 44), (255, 208, 92), (255, 246, 214)]


def fire_cone(w=48, h=19, seed=7):
    """Flame cone: narrow white-hot base at the left (mouth), widening and cooling to red ragged tips at the right."""
    import random
    rnd = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cy = h // 2
    jag = [rnd.uniform(-1.2, 1.2) for _ in range(w)]
    for x in range(w):
        t = x / (w - 1)
        half = 1.5 + t * (cy - 0.5) + jag[x] * t
        if x > w - 4:
            half *= 0.6 + 0.1 * (w - x)
        for y in range(h):
            d = abs(y - cy) / max(half, 0.5)
            if d > 1:
                continue
            heat = (1 - d) * (1.15 - 0.75 * t) + rnd.uniform(-0.08, 0.08)
            k = max(0, min(5, int(heat * 6)))
            if d > 0.85:
                k = min(k, 1)
            img.putpixel((x, y), FIRE_COL[k] + (255,))
    return img


def draw(spec, path):
    pal, rows = spec
    img = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if pal[ch]:
                img.putpixel((x, y), pal[ch] + (255,))
    img.save(path)


out = sys.argv[1]
os.makedirs(out, exist_ok=True)
draw(SPIRIT, os.path.join(out, "spirit_bolt.png"))
draw(CURSE, os.path.join(out, "curse_bolt.png"))
fire_cone().save(os.path.join(out, "fire_breath.png"))
