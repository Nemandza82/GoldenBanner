"""Comparison sheets for the new buildings and lairs (1x on grass next to castle/guild/tavern,
plus 2x). With --debug draws the meta footprint (magenta), anchor and door (cyan).
Usage: python art/buildings-new/sheets.py <out_dir> [--debug] [--base]
--base uses the unlit <key>_base.png + emission (closer to in-game) instead of the original."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1])
DEBUG = '--debug' in sys.argv
B = Path('assets/buildings')
FONT = ImageFont.truetype('tools/art/fonts/Alegreya.ttf', 15)
TITLE = ImageFont.truetype('tools/art/fonts/AlegreyaSC-Medium.ttf', 19)
grass = Image.open('assets/terrain/tiles/grass.png').convert('RGBA')
LEVELS = ['I', 'II', 'III', 'IV']
NAMES = {
    'temple': ['Shrine', 'Temple', 'High Temple', 'Sanctum'],
    'wizard_tower': ['Arcane Hut', 'Mage Tower', 'Arcane Tower', 'Arcane Spire'],
    'guild_knight': ['Training Yard', "Knights' Hall", 'Command Hall', "Paladin's Hall"],
    'guild_berserker': ['Warrior Hut', 'Berserker Lodge', 'War Lodge', 'Hall of Fury'],
    'monastery': ['Hermitage', 'Monastery', 'Abbey', 'Grand Monastery'],
    'wyvern_roost': ['Cliff Nest', 'Wyvern Roost', 'Nesting Cliff', 'Wyvern Aerie'],
    'sacred_grove': ['Boar Thicket', 'Forest Grove', 'Sacred Grove', 'Ancient Grove'],
    'swamp_lair': ['Hut', 'Shrine', 'Lair', 'Brood Nest'],
    'bog_mother_lair': ['Swamp Hut', 'Breeding Mound', 'Miasma Nest', "Bog Mother's Lair"],
}


def load(key):
    return Image.open(B / f'{key}.png').convert('RGBA'), json.loads((B / f'{key}_meta.json').read_text())


def ground(w, h):
    g = Image.new('RGBA', (w, h))
    for y in range(0, h, grass.height):
        for x in range(0, w, grass.width):
            g.paste(grass, (x, y))
    return g


def shadow(canvas, spr, meta, ox, oy):
    """Approximation of the in-game shadows: contact ellipse (foot*0.55, shifted up foot.y*0.3)
    and the sprite silhouette above the footprint centre line, squashed 0.32 and leaned up-left."""
    ax, ay = meta['anchor']
    fx, fy = meta['foot']
    a = np.asarray(spr.getchannel('A')) > 0
    k, ln = 0.65, 0.32
    W, H = canvas.size
    Ls = np.zeros((H, W), np.uint8)
    # inverse map: canvas (X, Y) -> sprite (x, y) with y = ay + (Y-oy-ay)/ln, x = X-ox - k*(y-ay)
    Y, X = np.mgrid[0:H, 0:W]
    ys = ay + (Y - oy - ay) / ln
    xs = (X - ox) - k * (ys - ay)
    yi, xi = np.round(ys).astype(int), np.round(xs).astype(int)
    ok = (yi >= 0) & (yi < min(int(ay), a.shape[0])) & (xi >= 0) & (xi < a.shape[1])
    Ls[ok] = np.where(a[yi[ok], xi[ok]], 255, 0)
    L = Image.fromarray(Ls)
    d = ImageDraw.Draw(L)
    cx, cy = ox + ax, oy + ay - fy * 0.3
    d.ellipse((cx - fx * 0.55, cy - fy * 0.55, cx + fx * 0.55, cy + fy * 0.55), fill=255)
    L = L.filter(ImageFilter.GaussianBlur(1.5)).point(lambda v: int(v * 0.55))
    canvas.paste(Image.new('RGBA', canvas.size, (12, 16, 8, 255)), (0, 0), L)


def row(items, title, gap=26, pad=18):
    """items: [(label, key)], sprites stand on one ground line (anchor y aligned)."""
    sprites = [(lab, *load(k)) for lab, k in items]
    above = max(m['anchor'][1] for _, _, m in sprites)
    below = max(s.height - m['anchor'][1] for _, s, m in sprites) + 30
    W = sum(max(s.width, 150) for _, s, _ in sprites) + gap * (len(sprites) - 1) + pad * 2
    top = 52
    H = int(top + above + below)
    c = ground(W, H)
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, W, top - 6), fill=(16, 15, 14, 255))
    d.text((pad, 4), title, fill=(255, 220, 140), font=TITLE)
    x = pad
    base = top + above
    for lab, s, m in sprites:
        slot = max(s.width, 150)
        ox, oy = x + (slot - s.width) // 2, int(base - m['anchor'][1])
        shadow(c, s, m, ox, oy)
        c.alpha_composite(s, (ox, oy))
        if DEBUG:
            ax, ay = ox + m['anchor'][0], oy + m['anchor'][1]
            fx, fy = m['foot']
            d.polygon([(ax - fx, ay), (ax, ay - fy), (ax + fx, ay), (ax, ay + fy)], outline=(255, 0, 255))
            d.ellipse((ax - 2, ay - 2, ax + 2, ay + 2), fill=(255, 0, 255))
            dx, dy = ax + m['door'][0], ay + m['door'][1]
            d.ellipse((dx - 3, dy - 3, dx + 3, dy + 3), outline=(0, 255, 255))
        d.text((x, top - 4 - 26 + 6 + 0), f'{lab}  {s.width}x{s.height}', fill=(235, 235, 235), font=FONT)
        x += slot + gap
    return c


def stack(imgs, gap=6):
    W = max(i.width for i in imgs)
    H = sum(i.height for i in imgs) + gap * (len(imgs) - 1)
    c = Image.new('RGBA', (W, H), (10, 10, 10, 255))
    y = 0
    for i in imgs:
        c.paste(i, (0, y))
        y += i.height + gap
    return c


def save(img, name):
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / f'{name}.png')
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(OUT / f'{name}-2x.png')
    print(OUT / f'{name}.png')


REF = [('castle II', 'castle_l2'), ('guild', 'guild_warrior'), ('tavern', 'tavern')]
sfx = '-debug' if DEBUG else ''


def lv(kind):
    return [(f'{LEVELS[i]}. {NAMES[kind][i]}', f'{kind}_l{i + 1}') for i in range(4)]


HERO = ['temple', 'wizard_tower', 'guild_knight', 'guild_berserker', 'monastery']
save(stack([row([REF[0]] + lv(k) + [REF[1], REF[2]], f'{k.replace("_", " ").title()}: levels I-IV, 1x on grass')
            for k in HERO]), f'A-hero-buildings{sfx}')
save(stack([row([REF[0]] + lv(k) + [('wolf den', 'lair')], f'{k.replace("_", " ").title()}: lair I-III, IV = boss map, 1x on grass')
            for k in ('wyvern_roost', 'sacred_grove', 'swamp_lair')]), f'B-lairs{sfx}')
save(stack([row([REF[0]] + lv('bog_mother_lair') + [('cave III', 'cave_l3')], "Bog Mother's Lair: stages I-IV (IV = boss lair), 1x on grass"),
            row([REF[0], ('Wolf King', 'wolf_king_den'), ('Bandit Lord', 'bandit_lord_hold')] + [('cave III', 'cave_l3')], 'Boss habitats, 1x on grass'),
            row([('Bone Abbot', 'bone_abbot_abbey'), ('Three-Headed Dragon', 'dragon_lair'), ('wolf den', 'lair')], 'Boss habitats, 1x on grass')]),
     f'C-boss-habitats{sfx}')
