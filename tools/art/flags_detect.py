"""Proposes pole flags (pennants) of building sprites for the 'flags' entries of export_buildings.py.
A flag candidate is a red (or green) cloth blob that is wider than tall, with a pole: a thin column
of opaque pixels right next to one end of the cloth that continues below it.
Run on sprites WITHOUT flags cut out (i.e. before adding 'flags' to the kind, or on git HEAD art).
Usage: python tools/art/flags_detect.py out.png key...   prints  key: rect (x0, y0, x1, y1), pole (x, y)
and draws the candidates (cyan rect, magenta pole point) at 3x."""
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw


def cloth_mask(rgba: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.int32)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    red = ((h <= 7) | (h >= 168)) & (s >= 100) & (v >= 40)
    green = (h >= 25) & (h <= 65) & (s >= 35) & (v >= 30)
    return (red | green) & (rgba[..., 3] > 0)


def detect(rgba: np.ndarray) -> list[dict]:
    a = rgba[..., 3] > 0
    H, W = a.shape
    m = cloth_mask(rgba)
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((2, 2), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m, 8)
    out = []
    for i in range(1, n):
        x, y, w, h, area = st[i]
        if area < 10 or area > 500 or w < 1.0 * h or w < 6:
            continue
        for side, px in (('left', x - 1), ('right', x + w)):
            best = None
            for cx in (px, px - 1 if side == 'left' else px + 1, x if side == 'left' else x + w - 1):
                if not 0 <= cx < W:
                    continue
                below = a[min(H - 1, y + h): min(H, y + h + 6), cx]
                above = a[max(0, y - 1): y + h, cx]
                if below.size >= 4 and below.mean() >= 0.8 and above.mean() >= 0.6:
                    # pole: opaque below the cloth, but a thin column (empty 2 px beside it, under the cloth)
                    best = cx
                    break
            if best is not None:
                # a pole flag flies against the sky: the 1-px ring around the cloth is mostly empty
                ring = []
                for xx in range(x, x + w):
                    for yy in (y - 1, y + h):
                        if 0 <= yy < H and xx != best:
                            ring.append(a[yy, xx])
                tip = x + w if side == 'left' else x - 1
                if 0 <= tip < W:
                    ring += [a[yy, tip] for yy in range(y, y + h)]
                if not ring or 1.0 - float(np.mean(ring)) < 0.55:
                    continue
                out.append({'rect': (int(x), int(y), int(x + w), int(y + h)), 'pole': (int(best), int(y)),
                            'side': side, 'area': int(area)})
                break
    return out


if __name__ == '__main__':
    tiles = []
    for k in sys.argv[2:]:
        rgba = np.asarray(Image.open(f'assets/buildings/{k}.png').convert('RGBA'))
        c = detect(rgba)
        print(f"{k}: " + ', '.join(f"{{'rect': {f['rect']}, 'pole': {f['pole']}}}" for f in c))
        im = Image.new('RGBA', (rgba.shape[1], rgba.shape[0]), (40, 40, 40, 255))
        im.alpha_composite(Image.fromarray(rgba))
        im = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
        d = ImageDraw.Draw(im)
        for f in c:
            x0, y0, x1, y1 = f['rect']
            d.rectangle((x0 * 3, y0 * 3, x1 * 3, y1 * 3), outline=(0, 255, 255))
            px, py = f['pole']
            d.ellipse((px * 3 - 3, py * 3 - 3, px * 3 + 3, py * 3 + 3), fill=(255, 0, 255))
        d.text((4, 4), k, fill=(255, 255, 0))
        tiles.append(im)
    W = sum(t.width for t in tiles)
    sheet = Image.new('RGB', (W, max(t.height for t in tiles)))
    x = 0
    for t in tiles:
        sheet.paste(t, (x, 0)); x += t.width
    sheet.save(sys.argv[1])
