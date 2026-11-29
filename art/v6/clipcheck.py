"""Report frames whose sprite touches the cell top or sides (clipped): python art/v6/clipcheck.py <unit>..."""
import sys, glob
import numpy as np
from PIL import Image
for u in sys.argv[1:]:
    bad = []
    for f in sorted(glob.glob(f'assets/units/{u}/*.png')):
        a = np.asarray(Image.open(f).convert('RGBA'))[..., 3] > 0
        if a[0].any() or a[:, 0].any() or a[:, -1].any(): bad.append(f.replace(chr(92), '/').split('/')[-1][:-4])
    r = np.where(a.any(1))[0]
    print(u, 'clipped:', bad or 'none')
