"""Export all pilot variants at in-game scale (same keying/resize/alpha as export_buildings.py)
and build the comparison sheets. Plinth-free variants keep the ORIGINAL scale (source px per
game px of the plinthed sprite), so the building is not enlarged when the plinth disappears."""
import os, sys
sys.path.insert(0, 'art/buildings-pilot')
import numpy as np
from PIL import Image, ImageDraw
from pilot_lib import crop_keyed

OUT = 'art/buildings-pilot/out'
SCR = sys.argv[1] if len(sys.argv) > 1 else None
os.makedirs(OUT, exist_ok=True)
WIDTH = {'castle': 250, 'guild_warrior': 215, 'tavern': 215, 'blacksmith': 195, 'lair': 225}
S = 'art/buildings-pilot/src/'


def scale_of(kind):
    return WIDTH[kind] / crop_keyed(f'art/env/src/{kind}-v2.png').width


def export(src, scale=None, width=None, mirror=False, name=None):
    spr = crop_keyed(Image.open(src))
    w = width or round(spr.width * scale)
    h = round(spr.height * w / spr.width)
    spr = spr.resize((w, h), Image.LANCZOS)
    a = np.asarray(spr.getchannel('A'))
    spr.putalpha(Image.fromarray(np.where(a >= 110, 255, 0).astype(np.uint8)))
    if mirror:
        spr = spr.transpose(Image.FLIP_LEFT_RIGHT)
    if name:
        spr.save(f'{OUT}/{name}.png')
    return spr


st = scale_of('tavern')
cur = {k: Image.open(f'assets/buildings/{k}.png').convert('RGBA') for k in WIDTH}
a1b1 = export(S + 'tavern-b1-src.png', st, mirror=True, name='tavern-A1-B1')
v = {
    'current': cur['tavern'],
    'A1 mirror': export('art/env/src/tavern-v2.png', st, mirror=True, name='tavern-A1'),
    'A1+B1 script': a1b1,
    'A1+B2 AI': export(S + 'tavern-b2h-src.png', st, mirror=True, name='tavern-A1-B2'),
    'A2 AI rework': export(S + 'tavern-a2v2-src.png', width=a1b1.width, name='tavern-A2'),
    'NEW concept': export(S + 'new-tavern-c3.png', width=a1b1.width, name='tavern-NEW-c3'),
}
for c in ['c1', 'c2', 'c4']:
    export(S + f'new-tavern-{c}.png', width=215, name=f'tavern-NEW-{c}-withplinth')
export(S + 'tavern-a2-src.png', st, name='tavern-A2-try1-failed')
# B comparison (tavern + castle) and the plinth-free set
bset = {}
for k in WIDTH:
    sc = scale_of(k)
    bset[k] = {'current': cur[k],
               'B1 script': export(S + f'{k}-b1-src.png', sc, name=f'{k}-B1'),
               'B2 AI cleanup': export(S + f'{k}-b2h-src.png', sc, name=f'{k}-B2')}
    bset[k]['B2 pure AI edit (failed)'] = export(S + f'{k}-b2v2-src.png', sc, name=f'{k}-B2pure-failed')

grass = Image.open('assets/terrain/tiles/grass.png').convert('RGBA')
LABEL = 18


def ground(w, h):
    g = Image.new('RGBA', (w, h))
    for y in range(0, h, grass.height):
        for x in range(0, w, grass.width):
            g.paste(grass, (x, y))
    return g


def contact_shadow(canvas, spr, x, y):
    """Small soft dark ellipse under the base (stand-in for the in-game CastShadow)."""
    from PIL import ImageFilter
    a = np.asarray(spr.getchannel('A')) > 0
    rows = np.where(a.any(1))[0]
    sh = Image.new('L', canvas.size, 0)
    d = ImageDraw.Draw(sh)
    bw = spr.width
    d.ellipse((x + bw * 0.12, y + spr.height - bw * 0.22, x + bw * 0.88, y + spr.height + 2), fill=110)
    sh = sh.filter(ImageFilter.GaussianBlur(4))
    dark = Image.new('RGBA', canvas.size, (10, 14, 6, 255))
    canvas.paste(dark, (0, 0), sh)


def row(items, bg, gap=24, pad=16, title=None):
    """items: list of (label, sprite). Sprites bottom-aligned on one ground line, 1x."""
    H = max(s.height for _, s in items)
    W = sum(s.width for _, s in items) + gap * (len(items) - 1) + pad * 2
    top = LABEL + 10 + (LABEL + 8 if title else 0)
    c = ground(W, H + top + pad) if bg == 'grass' else Image.new('RGBA', (W, H + top + pad), (24, 22, 20, 255))
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, W, top - 4), fill=(16, 15, 14, 255))
    if title:
        d.text((pad, 2), title, fill=(255, 220, 140), font_size=LABEL)
    x = pad
    for lab, s in items:
        y = top + H - s.height
        if bg == 'grass':
            contact_shadow(c, s, x, y)
        c.alpha_composite(s, (x, y))
        d.text((x, top - LABEL - 6), lab, fill=(235, 235, 235), font_size=LABEL - 4)
        x += s.width + gap
    return c


def stack(imgs, gap=6):
    W = max(i.width for i in imgs); H = sum(i.height for i in imgs) + gap * (len(imgs) - 1)
    c = Image.new('RGBA', (W, H), (10, 10, 10, 255)); y = 0
    for i in imgs:
        c.paste(i, (0, y)); y += i.height + gap
    return c


def save(img, name):
    img.save(f'{OUT}/{name}.png')
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(f'{OUT}/{name}-2x.png')
    if SCR:
        img.save(f'{SCR}/{name}.png')
        img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(f'{SCR}/{name}-2x.png')


tv = list(v.items())
sheet1 = stack([
    row(tv, 'dark', title='TAVERN variants, 1x (in-game scale), dark background'),
    row([('castle (current)', cur['castle'])] + tv + [('guild (current)', cur['guild_warrior'])], 'grass',
        title='On grass at 1x, next to the current castle and warriors guild (soft ellipse = stand-in for CastShadow)'),
])
save(sheet1, 'sheet1-tavern-variants')
sheetB = stack([row(list(bset[k].items()), g, title=f'{k.upper()}: plinth removal, 1x ({g})')
                for k in ('tavern', 'castle') for g in ('dark', 'grass')])
save(sheetB, 'sheet2-plinth-B1-vs-B2')
best = {k: bset[k]['B2 AI cleanup'] for k in WIDTH}
sheet3 = stack([
    row([(k, cur[k]) for k in WIDTH], 'grass', title='CURRENT (with plinth), 1x on grass'),
    row([(k + ' B2', best[k]) for k in WIDTH] + [('tavern NEW', v['NEW concept'])], 'grass',
        title='PLINTH-FREE set (B1 script cut + AI edge cleanup), 1x on grass, same scale as current'),
    row([(k + ' B1', bset[k]['B1 script']) for k in WIDTH], 'grass',
        title='PLINTH-FREE set, script only (B1), 1x on grass'),
])
save(sheet3, 'sheet3-all-plinth-free')
for k, s in best.items():
    print(k, 'current', cur[k].size, 'B1', bset[k]['B1 script'].size, 'B2', s.size)
print({k: s.size for k, s in v.items()})
