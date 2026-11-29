"""Pick a downscale so a sheet row matches the walk height of the same direction.
Body height = feet to the top-most row that has >= 4 opaque non-gold/non-glow pixels per sheet px
(staff heads, flames and glows sticking up are ignored).
Usage: python art/v5/fit_scale.py <sheet.png> <i,j,..> <unit> <dir> [--grid C,R] [--min-h N]"""
import sys, argparse
import numpy as np, cv2
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green, find_sprites, grid_sprites
from PIL import Image

def body_h(rgba, thr):
    a = rgba[..., 3] > 0
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(int)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    gold = (h >= 8) & (h <= 35) & (s > 110) & (v > 120)
    m = a & ~gold
    rows = np.where(m.sum(1) >= thr)[0]
    return (rows.max() - rows.min() + 1) if len(rows) else 0

ap = argparse.ArgumentParser(); ap.add_argument('sheet'); ap.add_argument('idx'); ap.add_argument('unit'); ap.add_argument('dir')
ap.add_argument('--grid'); ap.add_argument('--min-h', type=int, default=90); ap.add_argument('--anim', default='walk')
a = ap.parse_args()
rgba = key_green(Image.open(a.sheet))
sp = grid_sprites(rgba, *map(int, a.grid.split(','))) if a.grid else find_sprites(rgba, a.min_h)
hs = []
for i in map(int, a.idx.split(',')):
    x0, y0, x1, y1 = sp[i]; hs.append(body_h(rgba[y0:y1, x0:x1], 4))
ref = []
for k in range(4):
    f = np.asarray(Image.open(f'assets/units/{a.unit}/{a.anim}_{a.dir}_{k}.png').convert('RGBA'))
    ref.append(body_h(f, 2))
sh, rh = float(np.median(hs)), float(np.median(ref))
print(f'sheet body {hs} ref {ref} -> scale {sh / rh:.2f}')
