"""Removes the two red hammer banners and their poles from the cave_l3 source by script (user
2026-11-30): a mask (red cloth by colour inside the banner boxes + crossbar/pole/knob boxes) is
filled with the surrounding rock by exemplar patch copying at the art-pixel grid (1/4 res), so the
fill keeps the rock's pixel density. Original: art/cave-fix/cave_l3-orig.png.
Usage: python art/cave-fix/unflag.py [--preview out.png]"""
import sys
import cv2
import numpy as np
from PIL import Image

SRC = 'art/cave-fix/cave_l3-orig.png'
OUT = 'art/env/src/cave_l3-v3.png'
# (x0, y0, x1, y1) source px
BANNERS = [(370, 770, 670, 1350), (1505, 770, 1790, 1340)]
STICKS = [(370, 860, 670, 905), (500, 760, 545, 1420),       # left crossbar, pole + knob
          (1505, 860, 1790, 905), (1628, 760, 1676, 1330)]   # right crossbar, pole + knob

KEEP = [(1455, 1235, 1612, 1420)]                     # right fire bowl (its red-brown rim)


def make_mask(rgb: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV).astype(int)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    red = ((h <= 8) | (h >= 168)) & (s >= 80) & (v >= 35)
    light = (s < 60) & (v > 150)                       # white hammer emblem
    m = np.zeros(rgb.shape[:2], bool)
    for x0, y0, x1, y1 in BANNERS:
        sub = red[y0:y1, x0:x1]
        m[y0:y1, x0:x1] |= sub
        # emblem: light pixels enclosed by the red cloth (filled hull of the red part)
        cl = cv2.morphologyEx(sub.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((41, 41), np.uint8)).astype(bool)
        m[y0:y1, x0:x1] |= cl & light[y0:y1, x0:x1]
        m[y0:y1, x0:x1] |= cl
    flame = (h >= 9) & (h <= 35) & (s >= 120) & (v >= 150)
    for x0, y0, x1, y1 in STICKS:
        box = np.zeros_like(m); box[y0:y1, x0:x1] = True
        # stick pixels: brown/gold wood or dark outline, not rock blue-grey
        wood = ((h >= 5) & (h <= 30) & (s >= 70)) | (v < 45)
        m |= box & wood & ~flame
    m = cv2.dilate(m.astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool)
    m &= ~(flame)                                       # never touch the fire
    for x0, y0, x1, y1 in KEEP:
        m[y0:y1, x0:x1] = False
    return m


def fill(img: np.ndarray, mask: np.ndarray, src_ok: np.ndarray, P: int = 5, win: int = 60, seed: int = 1) -> np.ndarray:
    """Exemplar fill (onion peel, P x P patches, best SSD match among known patches within `win`)."""
    rng = np.random.default_rng(seed)
    img = img.astype(np.float32).copy(); known = ~mask.copy()
    H, W = mask.shape; r = P // 2
    while not known.all():
        kn = known.astype(np.uint8)
        border = (~known) & (cv2.dilate(kn, np.ones((3, 3), np.uint8)) > 0)
        ys, xs = np.nonzero(border)
        order = rng.permutation(len(ys))
        done = np.zeros_like(known)
        for i in order:
            y, x = ys[i], xs[i]
            if done[y, x] or known[y, x]:
                continue
            y0, y1, x0, x1 = max(0, y - r), min(H, y + r + 1), max(0, x - r), min(W, x + r + 1)
            tgt = img[y0:y1, x0:x1]; tk = known[y0:y1, x0:x1]
            best, bv = None, 1e18
            for _ in range(250):
                cy = int(rng.integers(max(r, y - win), min(H - r, y + win)))
                cx = int(rng.integers(max(r, x - win), min(W - r, x + win)))
                sy0, sx0 = cy - (y - y0), cx - (x - x0)
                sy1, sx1 = sy0 + (y1 - y0), sx0 + (x1 - x0)
                if sy0 < 0 or sx0 < 0 or sy1 > H or sx1 > W or not (known & src_ok)[sy0:sy1, sx0:sx1].all():
                    continue
                d = ((img[sy0:sy1, sx0:sx1] - tgt) ** 2).sum(-1)[tk].sum()
                if d < bv:
                    bv, best = d, (sy0, sx0)
            if best is None:
                continue
            sy0, sx0 = best
            src = img[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)]
            fillm = ~tk
            img[y0:y1, x0:x1][fillm] = src[fillm]
            known[y0:y1, x0:x1] = True; done[y0:y1, x0:x1] = True
    return img.astype(np.uint8)


if __name__ == '__main__':
    rgb = np.array(Image.open(SRC).convert('RGB'))
    m = make_mask(rgb)
    if '--preview' in sys.argv:
        pv = rgb.copy(); pv[m] = (255, 0, 255)
        Image.fromarray(pv).crop((300, 700, 1850, 1450)).resize((775, 375)).save(sys.argv[sys.argv.index('--preview') + 1])
        sys.exit()
    # work on the art-pixel grid (1/4), then scale back up nearest and paste only the masked pixels
    small = cv2.resize(rgb, (512, 512), interpolation=cv2.INTER_NEAREST)
    ms = cv2.resize(m.astype(np.uint8), (512, 512), interpolation=cv2.INTER_NEAREST).astype(bool)
    ms = cv2.dilate(ms.astype(np.uint8), np.ones((2, 2), np.uint8)).astype(bool)
    # patches are only copied from rock: no fire, glow, banner red or warm wood
    hs = cv2.cvtColor(small, cv2.COLOR_RGB2HSV).astype(int)
    warm = (hs[..., 0] <= 35) & (hs[..., 1] >= 90) | (hs[..., 0] >= 165) & (hs[..., 1] >= 80)
    green = (hs[..., 0] >= 50) & (hs[..., 0] <= 70) & (hs[..., 1] >= 200)
    src_ok = ~cv2.dilate((warm | green).astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
    f = fill(small, ms, src_ok, win=90)
    big = cv2.resize(f, (2048, 2048), interpolation=cv2.INTER_NEAREST)
    mb = cv2.resize(ms.astype(np.uint8), (2048, 2048), interpolation=cv2.INTER_NEAREST).astype(bool)
    out = rgb.copy(); out[mb] = big[mb]
    Image.fromarray(out).save(OUT)
    print('filled', int(mb.sum()), 'px')
