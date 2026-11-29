"""Auto-estimates anchor / foot / door (source px) of each new sprite and draws an overlay sheet.
Usage: python art/buildings-c3/measure.py <src_suffix> key...   (reads art/buildings-c3/src/<key>-<sfx>.png
or art/env/src/<key>-v3.png with sfx 'v3'); prints LEVEL_KINDS-style lines.
anchor: midpoint of the leftmost/rightmost points of the lower 45% (wall-base corners), lifted so
the footprint diamond (0.40 x 0.20 of the sprite width) does not reach below the sprite bottom;
door: lower right of the anchor (export_buildings pushes it out of the footprint)."""
import json
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green  # noqa: E402

sfx = sys.argv[1]
# key -> manual overrides: anchor / door / foot_src in source px, or 'fw' (foot half width as a
# fraction of the sprite width) and 'ground' (anchor = sprite bottom - ground * foot y: for sprites
# whose widest points are high up, e.g. dead branches of the swamp huts)
OV = {'swamp_lair_l1': {'fw': 0.32, 'ground': 1.05}, 'swamp_lair_l2': {'fw': 0.32, 'ground': 1.1}}
J = 'art/old-levels/measure.json'
res = json.load(open(J)) if os.path.exists(J) else {}
out = []
for k in sys.argv[2:]:
    p = f'art/env/src/{k}-v3.png' if sfx == 'v3' else f'art/old-levels/src/{k}-{sfx}.png'
    rgba = key_green(Image.open(p))
    a = rgba[..., 3] > 0
    ys, xs = np.nonzero(a)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    W = x1 - x0
    low = a.copy(); low[: int(y1 - (y1 - y0) * 0.45)] = False
    lys, lxs = np.nonzero(low)
    xl, xr = lxs.min(), lxs.max()
    yl, yr = lys[lxs == xl].mean(), lys[lxs == xr].mean()
    o = OV.get(k, {})
    fw = o.get('fw', 0.40)
    fx, fy = round(fw * W), round(fw / 2 * W)
    cx, cy = (xl + xr) / 2, (yl + yr) / 2
    cy = min(cy, y1 - fy * 0.85)
    if 'ground' in o:
        cx, cy = (x0 + x1) / 2, y1 - fy * o['ground']
    door = (cx + 0.12 * W, cy + fy * 0.5)
    cx, cy = o.get('anchor', (cx, cy)); door = o.get('door', door); fx, fy = o.get('foot_src', (fx, fy))
    print(f"    '{k}': {{'anchor': ({round(cx)}, {round(cy)}), 'door': ({round(door[0])}, {round(door[1])}), "
          f"'foot_src': ({fx}, {fy})}},")
    res[k] = {'anchor': [round(cx), round(cy)], 'door': [round(door[0]), round(door[1])], 'foot_src': [fx, fy]}
    im = Image.open(p).convert('RGB')
    d = ImageDraw.Draw(im)
    d.polygon([(cx - fx, cy), (cx, cy - fy), (cx + fx, cy), (cx, cy + fy)], outline=(255, 0, 255), width=6)
    d.ellipse((cx - 12, cy - 12, cx + 12, cy + 12), fill=(255, 0, 255))
    d.ellipse((door[0] - 14, door[1] - 14, door[0] + 14, door[1] + 14), outline=(0, 255, 255), width=6)
    d.text((10, 10), k, fill=(0, 0, 0))
    im.thumbnail((400, 400)); out.append(im)
cols = 6
sheet = Image.new('RGB', (400 * cols, 400 * ((len(out) + cols - 1) // cols)), (30, 30, 30))
for i, im in enumerate(out):
    sheet.paste(im, ((i % cols) * 400, (i // cols) * 400))
json.dump(res, open(J, 'w'), indent=0)
os.makedirs('art/old-levels/out', exist_ok=True)
sheet.save('art/old-levels/out/measure.png')
