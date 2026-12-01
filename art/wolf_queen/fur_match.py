"""Wolf Queen fur colour match (no AI re-run). The back-view sheets came out beige-cream and some darker;
the front/side sheets (walk-S-a, walk-E-a) are white-grey. For each sheet the FUR pixels (opaque, not the red
cloak, not gold/amber, not the green screen) are matched in Lab to the reference fur: mean and spread of L,
and the a/b cast moved to the reference cast (per pixel shift, so shading and texture stay). Cloak, crown,
medallions, eyes and mouth are untouched.
Usage: python art/wolf_queen/fur_match.py --stats            (fur stats of every sheet)
       python art/wolf_queen/fur_match.py <key>[:lum] ...      writes art/wolf_queen/tm/<key>.png
       (lum = 0..1 how much of the L mean/spread match to apply, default 1)"""
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, 'tools/art')
from slice_sheet import key_green  # noqa: E402

SRC = 'art/wolf_queen/src'
REF = ['walk-S-a', 'walk-E-a']


def fur_mask(rgba: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(int)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    red = ((h <= 10) | (h >= 160)) & (s >= 70)
    gold = (h >= 10) & (h <= 40) & (s >= 90)
    return (rgba[..., 3] > 0) & ~red & ~gold & (s < 90) & (v > 40)


def lab(rgb: np.ndarray) -> np.ndarray:
    return cv2.cvtColor(np.ascontiguousarray(rgb), cv2.COLOR_RGB2LAB).astype(np.float32)


def stats(key: str):
    rgba = key_green(Image.open(f'{SRC}/{key}.png'))
    m = fur_mask(rgba)
    L = lab(rgba[..., :3])[m]
    return L.mean(0), L[:, 0].std(), rgba, m


def match(key: str, lum: float = 1.0) -> None:
    rs = [stats(k) for k in REF]
    rmean = np.mean([r[0] for r in rs], 0)
    rstd = np.mean([r[1] for r in rs])
    mean, std, rgba, m = stats(key)
    L = lab(rgba[..., :3])
    f = L[m]
    newL = (f[:, 0] - mean[0]) * (1 + lum * (rstd / max(std, 1e-3) - 1)) + mean[0] + lum * (rmean[0] - mean[0])
    f[:, 0] = np.clip(newL, 0, 255)
    f[:, 1] += rmean[1] - mean[1]
    f[:, 2] += rmean[2] - mean[2]
    L[m] = f
    rgb = cv2.cvtColor(np.clip(L, 0, 255).astype(np.uint8), cv2.COLOR_LAB2RGB)
    out = np.asarray(Image.open(f'{SRC}/{key}.png').convert('RGB')).copy()
    out[m] = rgb[m]
    os.makedirs('art/wolf_queen/tm', exist_ok=True)
    Image.fromarray(out).save(f'art/wolf_queen/tm/{key}.png')
    print(key, 'L %.0f->%.0f  a %.1f->%.1f  b %.1f->%.1f' % (mean[0], rmean[0], mean[1], rmean[1], mean[2], rmean[2]))


if __name__ == '__main__':
    if sys.argv[1] == '--stats':
        for f in sorted(os.listdir(SRC)):
            if f.endswith('.png') and not f.startswith('portrait'):
                mean, std, _, _ = stats(f[:-4])
                print('%-14s L %5.1f (sd %4.1f)  a %5.1f  b %5.1f' % (f[:-4], mean[0], std, mean[1], mean[2]))
    else:
        for arg in sys.argv[1:]:
            k, _, lum = arg.partition(':')
            match(k, float(lum) if lum else 1.0)
