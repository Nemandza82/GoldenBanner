"""Game icon from the user's sheet (concept/golden-banner-sheet.png), cut out by script, no AI.
Variants: A = the red banner with the golden star emblem (UI elements panel; "Golden Banner"),
          B = the title logo (sword over the red banner emblem),
          C = A on a dark rounded tile with a gold rim (contrast on light desktops).
The cut-out keeps every pixel that is not the sheet's dark, unsaturated background (flood fill from the
crop border), then the sprite is scaled with nearest neighbour (pixel art) into a square canvas.
Small sizes (16-48) are box-downscaled from the 256 master and get a 1 px dark outline so the
silhouette reads on any desktop.
Usage: python tools/art/make_icon.py <out_dir> [A|B|C]   -> <out_dir>/icon_<V>_<size>.png, icon_<V>.ico
       python tools/art/make_icon.py --install <V>       -> icon.png (256) + icon.ico at the project root"""
import sys

import cv2
import numpy as np
from PIL import Image

SHEET = 'concept/golden-banner-sheet.png'
F = 1536 / 1400                      # crop boxes below are in the 1400-wide view of the sheet
BOX = {'A': (1318, 356, 1386, 451), 'B': (12, 18, 98, 162)}   # A: gold rod + banner cloth to its point, no tassels
SIZES = [16, 24, 32, 48, 64, 128, 256]


def cutout(v: str) -> Image.Image:
    im = np.asarray(Image.open(SHEET).convert('RGB'))
    x0, y0, x1, y1 = (round(c * F) for c in BOX[v])
    rgb = im[y0:y1, x0:x1].copy()
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV).astype(int)
    bgish = ((hsv[..., 2] < 60) & (hsv[..., 1] < 120)) | (hsv[..., 2] < 35)
    # background = dark pixels connected to the crop border
    n, lab = cv2.connectedComponents(bgish.astype(np.uint8), connectivity=4)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border)) & bgish
    a = (~bg).astype(np.uint8) * 255
    # keep the real parts (cloth, gold rod, sword): drop specks and anything that starts in the bottom 12%
    # (tassel tops cut by the box)
    k, lab2, st, _ = cv2.connectedComponentsWithStats((a > 0).astype(np.uint8), 8)
    H = a.shape[0]
    for i in range(1, k):
        if st[i, cv2.CC_STAT_AREA] < 25 or st[i, cv2.CC_STAT_TOP] > 0.88 * H or st[i, cv2.CC_STAT_WIDTH] <= 3:
            a[lab2 == i] = 0
    out = np.dstack([rgb, a])
    ys, xs = np.nonzero(a)
    return Image.fromarray(out[ys.min():ys.max() + 1, xs.min():xs.max() + 1])


def outline(img: Image.Image, color=(18, 12, 10, 255)) -> Image.Image:
    a = np.asarray(img)[..., 3] > 0
    ring = cv2.dilate(a.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & ~a
    arr = np.asarray(img).copy()
    arr[ring] = color
    return Image.fromarray(arr)


def punch(img: Image.Image) -> Image.Image:
    """Small sizes: brighten the gold emblem and deepen the cloth so the star survives the downscale."""
    a = np.asarray(img).copy()
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    gold = (hsv[..., 0] >= 10) & (hsv[..., 0] <= 30) & (hsv[..., 1] > 80) & (hsv[..., 2] > 90)
    hsv[..., 2] = np.where(gold, np.minimum(255, hsv[..., 2] * 1.35), hsv[..., 2] * 0.92)
    hsv[..., 1] = np.where(gold, np.minimum(255, hsv[..., 1] * 1.1), hsv[..., 1])
    a[..., :3] = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB)
    return Image.fromarray(a)


def master(v: str) -> Image.Image:
    spr = cutout('A' if v == 'C' else v)
    S = 256
    pad = 34 if v == 'C' else 10
    k = max(1, int((S - 2 * pad) / max(spr.size)))
    big = spr.resize((spr.width * k, spr.height * k), Image.NEAREST)
    if max(big.size) < S - 2 * pad:                       # finish to the size with a smooth step
        s = (S - 2 * pad) / max(big.size)
        big = big.resize((round(big.width * s), round(big.height * s)), Image.NEAREST)
    can = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    if v == 'C':
        tile = np.zeros((S, S, 4), np.uint8)
        cv2.rectangle(tile, (8, 8), (S - 9, S - 9), (24, 20, 22, 255), -1)
        r = 36
        mask = np.zeros((S, S), np.uint8)
        cv2.rectangle(mask, (8 + r, 8), (S - 9 - r, S - 9), 255, -1)
        cv2.rectangle(mask, (8, 8 + r), (S - 9, S - 9 - r), 255, -1)
        for cx, cy in ((8 + r, 8 + r), (S - 9 - r, 8 + r), (8 + r, S - 9 - r), (S - 9 - r, S - 9 - r)):
            cv2.circle(mask, (cx, cy), r, 255, -1)
        rim = cv2.dilate(mask, np.ones((9, 9), np.uint8)) & ~mask
        tile[..., 3] = 0
        tile[mask > 0] = (28, 22, 24, 255)
        tile[rim > 0] = (176, 132, 52, 255)
        can = Image.fromarray(tile)
    can.alpha_composite(big, ((S - big.width) // 2, (S - big.height) // 2))
    return can


def sizes(v: str) -> dict:
    m = master(v)
    out = {256: m}
    for s in SIZES[:-1]:
        im = m.resize((s, s), Image.BOX)
        a = np.asarray(im).copy()
        a[..., 3] = np.where(a[..., 3] >= 100, 255, 0)
        im = Image.fromarray(a)
        if s <= 48:
            im = punch(im)
            if v != 'C':
                im = outline(im)
        out[s] = im
    return out


if __name__ == '__main__':
    if sys.argv[1] == '--install':
        v = sys.argv[2]
        ims = sizes(v)
        ims[256].save('icon.png')
        ims[256].save('icon.ico', sizes=[(s, s) for s in SIZES], append_images=[ims[s] for s in SIZES[:-1]])
        print('icon.png + icon.ico from variant', v)
    else:
        d = sys.argv[1]
        for v in (sys.argv[2:] or ['A', 'B', 'C']):
            ims = sizes(v)
            for s, im in ims.items():
                im.save(f'{d}/icon_{v}_{s}.png')
            ims[256].save(f'{d}/icon_{v}.ico', sizes=[(s, s) for s in SIZES], append_images=[ims[s] for s in SIZES[:-1]])
