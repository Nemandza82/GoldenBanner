"""Auto-estimates the wall-base diamond of each new sprite (source px) and draws an overlay."""
import sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, 'tools/art')
from slice_sheet import key_green
keys = sys.argv[1:]
out = []
for k in keys:
    rgba = key_green(Image.open(f'art/env/src/{k}-v3.png'))
    a = rgba[..., 3] > 0
    ys, xs = np.nonzero(a)
    y1 = ys.max(); y0 = ys.min()
    H = y1 - y0
    low = a.copy(); low[: int(y1 - H * 0.45)] = False
    lys, lxs = np.nonzero(low)
    xl, xr = lxs.min(), lxs.max()
    yl = lys[lxs == xl].mean(); yr = lys[lxs == xr].mean()
    bx = lxs[lys == y1].mean()
    cx, cy = (xl + xr) / 2, (yl + yr) / 2
    print(k, 'bbox', xs.min(), y0, xs.max(), y1, 'L', xl, round(yl), 'R', xr, round(yr), 'bottom', round(bx), y1, 'center', round(cx), round(cy))
    im = Image.open(f'art/env/src/{k}-v3.png').convert('RGB')
    d = ImageDraw.Draw(im)
    d.polygon([(xl, yl), (cx, cy - (xr - xl) / 4), (xr, yr), (cx, cy + (xr - xl) / 4)], outline=(255, 0, 255), width=5)
    d.ellipse((cx - 10, cy - 10, cx + 10, cy + 10), fill=(255, 0, 255))
    im.thumbnail((512, 512)); out.append(im)
sheet = Image.new('RGB', (512 * min(5, len(out)), 512 * ((len(out) + 4) // 5)))
for i, im in enumerate(out):
    sheet.paste(im, ((i % 5) * 512, (i // 5) * 512))
sheet.save('art/buildings-new/out/measure.png')
