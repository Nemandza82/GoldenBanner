"""Building lights: extracts the painted warm glow (torch flames, lit windows, forge, lanterns)
from each building sprite into an emission layer and light points.

For assets/buildings/<name>.png writes (never touches the original):
  <name>_base.png   - the sprite with the glow pixels toned down (the emission layer adds it back)
  <name>_emit.png   - the glow pixels only (added on top in game, flickers)
  <name>_lights.json - [{"pos": [x, y] (texture px from the top-left), "radius": px,
                        "color": [r, g, b] 0..1, "kind": "flame"|"window"|"forge"}]
Runtime: scripts/building_lights.gd (BuildingLights.attach).
Usage: python tools/art/export_lights.py [names...]   (default: every building)
Writes art/buildings-lights-preview.png (mask + light points) for a visual check."""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

DIR = Path('assets/buildings')
BASE_KEEP = 0.35
FORGES = {'blacksmith'}  # buildings whose biggest glow is a forge (bigger, stronger light)  # share of the glow left in the base sprite (the rest is emission)


def glow_mask(rgba: np.ndarray) -> np.ndarray:
    rgb = np.ascontiguousarray(rgba[..., :3])
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV).astype(np.int32)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    warm = (h >= 5) & (h <= 30) & (s >= 140) & (v >= 205)   # orange/yellow fire and lamplight
    hot = (s < 110) & (v >= 235) & (rgb[..., 0] > 225) & (rgb[..., 1] > 200)  # white-hot cores
    m = (warm | hot) & (rgba[..., 3] > 0)
    # drop single stray pixels
    n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
    keep = np.zeros_like(m)
    for i in range(1, n):
        if st[i, 4] >= 4:
            keep |= lab == i
    return keep


def lights(rgba: np.ndarray, mask: np.ndarray) -> list[dict]:
    grouped = cv2.dilate(mask.astype(np.uint8), np.ones((7, 7), np.uint8))
    n, lab, st, cen = cv2.connectedComponentsWithStats(grouped, connectivity=8)
    out = []
    for i in range(1, n):
        part = mask & (lab == i)
        area = int(part.sum())
        if area < 6:
            continue
        x, y, w, h = st[i, :4]
        col = rgba[..., :3][part].astype(np.float32).mean(0) / 255.0
        col = np.clip(col / max(col.max(), 1e-3), 0, 1)          # full-brightness hue
        hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)[part]
        if area > 70 and w >= h:
            kind = 'forge'      # wide, large glow (forge mouth)
        elif h >= w * 1.1 or area > 40:
            kind = 'flame'      # torches and candles: taller than wide
        else:
            kind = 'window'     # lit windows and lantern panes: steady
        radius = {'flame': 46, 'window': 38, 'forge': 90}[kind] + min(40, int(np.sqrt(area) * 3))
        ys, xs = np.nonzero(part)
        out.append({'pos': [round(float(xs.mean()), 1), round(float(ys.mean()), 1)], 'radius': radius,
                    'color': [round(float(c), 3) for c in col], 'kind': kind, 'area': area})
    return out


def main() -> None:
    names = sys.argv[1:] or [p.stem for p in DIR.glob('*.png') if not p.stem.endswith(('_base', '_emit'))]
    previews = []
    for name in names:
        src = DIR / f'{name}.png'
        rgba = np.asarray(Image.open(src).convert('RGBA')).copy()
        mask = glow_mask(rgba)
        emit = np.zeros_like(rgba)
        emit[mask] = rgba[mask]
        emit[mask, :3] = (rgba[mask, :3].astype(np.float32) * (1.0 - BASE_KEEP)).astype(np.uint8)
        base = rgba.copy()
        base[mask, :3] = (rgba[mask, :3].astype(np.float32) * BASE_KEEP).astype(np.uint8)
        Image.fromarray(base).save(DIR / f'{name}_base.png')
        Image.fromarray(emit).save(DIR / f'{name}_emit.png')
        pts = lights(rgba, mask)
        if name in FORGES and pts:
            max(pts, key=lambda p: p['area'])['kind'] = 'forge'
        (DIR / f'{name}_lights.json').write_text(json.dumps(pts, indent=1))
        print(f'{name}: {int(mask.sum())} glow px, {len(pts)} lights',
              ', '.join(f"{p['kind']}@{p['pos']}" for p in pts))
        pv = Image.fromarray(rgba).convert('RGBA')
        d = ImageDraw.Draw(pv)
        for p in pts:
            x, y = p['pos']
            c = {'flame': (255, 60, 0), 'window': (0, 200, 255), 'forge': (255, 0, 255)}[p['kind']]
            d.ellipse((x - 3, y - 3, x + 3, y + 3), outline=c)
        previews.append(pv)
    if previews:
        W = sum(p.width for p in previews) + 10 * len(previews)
        H = max(p.height for p in previews)
        sheet = Image.new('RGBA', (W, H), (30, 30, 30, 255))
        x = 0
        for p in previews:
            sheet.alpha_composite(p, (x, H - p.height))
            x += p.width + 10
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save('art/buildings-lights-preview.png')


if __name__ == '__main__':
    main()
