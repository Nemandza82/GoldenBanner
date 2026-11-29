"""Scale that makes the given sheet blobs <target> game px tall (median of full heights, or body height
without gold/glow like art/v5/fit_scale.py with --body).
Usage: python art/v6/scale_for.py <sheet.png> <i,j,..|all> <target_h> [--grid C,R] [--min-h N] [--width]"""
import sys, argparse
import numpy as np
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green, find_sprites, grid_sprites
from PIL import Image
ap = argparse.ArgumentParser(); ap.add_argument('sheet'); ap.add_argument('idx'); ap.add_argument('target', type=float)
ap.add_argument('--grid'); ap.add_argument('--min-h', type=int, default=90); ap.add_argument('--width', action='store_true')
a = ap.parse_args()
rgba = key_green(Image.open(a.sheet))
sp = grid_sprites(rgba, *map(int, a.grid.split(','))) if a.grid else find_sprites(rgba, a.min_h)
ids = range(len(sp)) if a.idx == 'all' else map(int, a.idx.split(','))
hs = [(sp[i][2] - sp[i][0]) if a.width else (sp[i][3] - sp[i][1]) for i in ids]
print(f'{len(sp)} sprites, sizes {hs} -> scale {np.median(hs) / a.target:.2f}')
