"""Comparison sheets for art/old-levels: each kind's levels next to castle_l2 at 1x/2x, before/after for
the rangers' guild and marketplace (before = git HEAD sprites), in-game upgrade composites (from
tools/art/building_preview.tscn --upgrade=... shots in <out>/game and <out>/game_night).
Usage: python art/old-levels/sheets.py <out_dir>"""
import os
import subprocess
import sys
from PIL import Image, ImageDraw

S = sys.argv[1]
A = 'assets/buildings'
LEVELS = {'guild_warrior': 4, 'tavern': 4, 'blacksmith': 3, 'guild_ranger': 4, 'marketplace': 3,
          'guild_knight': 4, 'guild_berserker': 4}
BEFORE = {'guild_ranger': 3, 'marketplace': 3, 'guild_knight': 4, 'guild_berserker': 4}  # levels at git HEAD


def row_sheet(paths, labels, scale, out, bg=(52, 58, 48)):
    ims = []
    for p in paths:
        im = Image.open(p).convert('RGBA')
        fp = p[:-4] + '_flags.png'                   # pole flags are cut out into their own layer
        if os.path.exists(fp):
            im.alpha_composite(Image.open(fp).convert('RGBA'))
        ims.append(im)
    pad = 12
    W = sum(i.width for i in ims) * scale + pad * (len(ims) + 1)
    H = max(i.height for i in ims) * scale + pad * 2 + 14
    sh = Image.new('RGBA', (W, H), bg + (255,))
    d = ImageDraw.Draw(sh)
    x = pad
    for im, lab in zip(ims, labels):
        im2 = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        sh.alpha_composite(im2, (x, H - pad - im2.height))
        d.text((x, 4), f'{lab} {im.width}x{im.height}', fill=(230, 230, 200))
        x += im2.width + pad
    sh.convert('RGB').save(out)


tmp = f'{S}/tmp_before'
os.makedirs(tmp, exist_ok=True)
for k, n in LEVELS.items():
    ps = [f'{A}/castle_l2.png'] + [f'{A}/{k}_l{i}.png' for i in range(1, n + 1)]
    ls = ['castle_l2'] + [f'{k}_l{i}' for i in range(1, n + 1)]
    for sc in (1, 2):
        row_sheet(ps, ls, sc, f'{S}/{k}_levels_{sc}x.png')
for k, nb in BEFORE.items():
    for i in range(1, nb + 1):
        with open(f'{tmp}/{k}_l{i}.png', 'wb') as f:
            f.write(subprocess.run(['git', 'show', f'HEAD:{A}/{k}_l{i}.png'], capture_output=True).stdout)
    for sc in (1, 2):
        row_sheet([f'{A}/castle_l2.png'] + [f'{tmp}/{k}_l{i}.png' for i in range(1, nb + 1)],
                  ['castle_l2'] + [f'BEFORE l{i}' for i in range(1, nb + 1)], sc, f'{tmp}/b.png')
        a, b = Image.open(f'{tmp}/b.png'), Image.open(f'{S}/{k}_levels_{sc}x.png')
        c = Image.new('RGB', (max(a.width, b.width), a.height + b.height), (20, 20, 20))
        c.paste(a, (0, 0)); c.paste(b, (0, a.height))
        c.save(f'{S}/{k}_before_after_{sc}x.png')
W, H = 420, 330
for sub, name in (('game', 'day'), ('game_night', 'night')):
    if not os.path.isdir(f'{S}/{sub}'):
        continue
    sheet = Image.new('RGB', (W * 4, H * len(LEVELS)), (20, 20, 20))
    for j, (k, n) in enumerate(LEVELS.items()):
        for i in range(n):
            im = Image.open(f'{S}/{sub}/up_{k}_l{i + 1}.png').convert('RGB')
            sheet.paste(im.crop((400 - W // 2, 250 - H // 2 - 20, 400 + W // 2, 250 + H // 2 - 20)), (i * W, j * H))
    sheet.save(f'{S}/ingame_upgrade_{name}.png')
import shutil  # noqa: E402
shutil.rmtree(tmp)
