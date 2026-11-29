"""Scale for a sheet so the given frames match the exported walk of the same direction.
python art/v6/fit.py <sheet> <idx,..> <unit> <dir> [--grid C,R] [--min-h N] [--width] [--walk-frames 0,1,2,3] [--anim walk]
Compares the median bbox height (or width) of the sheet frames with the median of the walk frames (game px)."""
import sys, argparse
import numpy as np
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green, find_sprites, grid_sprites
from PIL import Image
ap = argparse.ArgumentParser(); ap.add_argument('sheet'); ap.add_argument('idx'); ap.add_argument('unit'); ap.add_argument('dir')
ap.add_argument('--grid'); ap.add_argument('--min-h', type=int, default=90); ap.add_argument('--width', action='store_true')
ap.add_argument('--walk-frames', default='0,1,2,3'); ap.add_argument('--anim', default='walk'); ap.add_argument('--q', action='store_true')
a = ap.parse_args()
rgba = key_green(Image.open(a.sheet))
sp = grid_sprites(rgba, *map(int, a.grid.split(','))) if a.grid else find_sprites(rgba, a.min_h)
k = 0 if a.width else 1
hs = [sp[i][k + 2] - sp[i][k] for i in map(int, a.idx.split(','))]
ref = []
for j in map(int, a.walk_frames.split(',')):
    m = np.asarray(Image.open(f'assets/units/{a.unit}/{a.anim}_{a.dir}_{j}.png').convert('RGBA'))[..., 3] > 0
    ax = np.where(m.any(0 if a.width else 1))[0]; ref.append(ax.max() - ax.min() + 1)
s = float(np.median(hs)) / float(np.median(ref))
print(f'{s:.2f}' if a.q else f'sheet {hs} walk {ref} -> scale {s:.2f}')
