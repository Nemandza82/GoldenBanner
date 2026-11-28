"""UI icons from the concept icons: assets/ui/icon_<kind>.png (64x64).
Header icons (tower, scales, bow) are keyed off the dark backdrop; the lair icons keep their frame."""
import sys
import cv2
import numpy as np
from PIL import Image
sys.path.insert(0, 'art/buildings-new')
from crops import CROPS

for k in ('guard_tower', 'marketplace', 'guild_ranger', 'graveyard', 'cave'):
    f, box = CROPS[f'icon_{k}']
    im = np.asarray(Image.open(f).convert('RGB').crop(box))
    rgba = np.dstack([im, np.full(im.shape[:2], 255, np.uint8)])
    if k not in ('graveyard', 'cave'):
        v = im.max(2)
        fg = (v > 48).astype(np.uint8)
        n, lab, st, _ = cv2.connectedComponentsWithStats(fg, 8)
        keep = np.isin(lab, [i for i in range(1, n) if st[i, 4] >= 6])
        keep = cv2.morphologyEx(keep.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)).astype(bool)
        rgba[..., 3] = np.where(keep, 255, 0)
        ys, xs = np.nonzero(keep)
        rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    img = Image.fromarray(rgba)
    s = 64 / max(img.size)
    img = img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)
    a = np.asarray(img)[..., 3]
    img.putalpha(Image.fromarray(np.where(a >= 110, 255, 0).astype(np.uint8)))
    out = Image.new('RGBA', (64, 64), (0, 0, 0, 0))
    out.alpha_composite(img, ((64 - img.width) // 2, (64 - img.height) // 2))
    out.save(f'assets/ui/icon_{k}.png')
    print(k, img.size)
