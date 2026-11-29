"""Like art/v6/fit.py, but measures BODY height: rows whose opaque width is >= --frac of the widest row
(drops thin bow tips, staffs, raised swords). python art/v7/fit2.py <sheet> <idx,..> <unit> <dir> [--grid 4,1] [--frac 0.18] [--anim walk]"""
import sys, argparse
import numpy as np
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green, find_sprites, grid_sprites
from PIL import Image
ap = argparse.ArgumentParser(); ap.add_argument('sheet'); ap.add_argument('idx'); ap.add_argument('unit'); ap.add_argument('dir')
ap.add_argument('--grid'); ap.add_argument('--min-h', type=int, default=90); ap.add_argument('--frac', type=float, default=0.18)
ap.add_argument('--anim', default='walk')
a = ap.parse_args()
def body(m):
    w = m.sum(1); r = np.where(w >= a.frac * w.max())[0]; return r.max() - r.min() + 1
rgba = key_green(Image.open(a.sheet))
sp = grid_sprites(rgba, *map(int, a.grid.split(','))) if a.grid else find_sprites(rgba, a.min_h)
hs = [body(rgba[y0:y1, x0:x1, 3] > 0) for x0, y0, x1, y1 in (sp[int(i)] for i in a.idx.split(','))]
ref = [body(np.asarray(Image.open(f'assets/units/{a.unit}/{a.anim}_{a.dir}_{j}.png').convert('RGBA'))[..., 3] > 0) for j in range(4)]
print(f'sheet {hs} walk {ref} -> scale {np.median(hs) / np.median(ref):.2f}')
