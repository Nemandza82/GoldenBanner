"""Terrain props at the 1 px standard: green-screen sheets (art/terrain/src/sheet-*.png) ->
assets/terrain/props/<name>.png + assets/terrain/props/props.json ({category: [names]}).
Indices are the numbers printed by `slice_sheet.py <sheet> --index out.png --min-h 12`.
Each prop is a list of blob indices (multi-part props like bone piles are merged) and a target
WORLD size ('w' or 'h' in px, see docs/ART-STANDARD.md). Blobs are cut by their own masks, so
overlapping bounding boxes on the sheet do not leak into each other.
Writes art/terrain/props-preview.png (all props next to a hero for a scale check)."""
import json, sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, 'tools/art')
from pixel_standard import key_green, find_sprites, to_world, save_png  # noqa: E402

SRC = Path('art/terrain/src')
OUT = Path('assets/terrain/props')

# sheet: {name: (category, [blob indices], 'w'|'h', size)}
PROPS = {
    'trees': {
        'pine_0': ('conifer', [0], 'h', 140), 'pine_1': ('conifer', [1], 'h', 130),
        'pine_2': ('conifer', [2], 'h', 122), 'pine_3': ('conifer', [3], 'h', 136),
        'pine_4': ('conifer', [4], 'h', 124), 'pine_5': ('conifer', [5], 'h', 84),
        'pine_6': ('young', [11], 'h', 72),
        'oak_autumn_0': ('autumn', [6], 'h', 114), 'oak_autumn_1': ('autumn', [7], 'h', 116),
        'oak_0': ('leafy', [8], 'h', 110),
        'dead_0': ('dead', [9], 'h', 102), 'dead_1': ('dead', [10], 'h', 94),
    },
    'cliffs': {
        'cliff_0': ('cliff', [0], 'w', 200), 'cliff_1': ('cliff', [1], 'w', 160),
        'cliff_2': ('cliff', [2], 'w', 120), 'cliff_3': ('cliff', [3], 'w', 210),
        'boulder_0': ('boulder', [6], 'w', 66), 'boulder_1': ('boulder', [7], 'w', 78),
        'boulder_2': ('boulder', [4], 'w', 48), 'boulder_3': ('boulder', [5, 8, 9, 10], 'w', 54),
        'boulder_4': ('boulder', [11, 14, 15], 'w', 44), 'boulder_5': ('boulder', [12], 'w', 30),
    },
    'ruins': {
        'ruins_0': ('ruins', [0], 'w', 190), 'ruins_1': ('ruins', [1], 'w', 150),
        'bridge_d': ('bridge_d', [2], 'w', 210),
        'pillar_0': ('pillar', [3], 'h', 52), 'pillar_1': ('pillar', [4], 'h', 46),
        'pillar_2': ('pillar', [5], 'w', 38), 'pillar_3': ('pillar', [6], 'w', 30),
    },
    'bridges': {
        'bridge_h': ('bridge_h', [0], 'w', 200), 'bridge_v': ('bridge_v', [1], 'h', 190),
    },
    'small': {
        'bush_0': ('bush', [0], 'w', 34), 'bush_1': ('bush', [1], 'w', 34), 'bush_2': ('bush', [2], 'w', 32),
        'stump_0': ('stump', [3], 'w', 24), 'log_0': ('log', [4], 'w', 40),
        'rock_0': ('rock', [5], 'w', 16), 'rock_1': ('rock', [6], 'w', 22), 'rock_2': ('rock', [7], 'w', 18),
        'rock_3': ('rock', [8, 11], 'w', 14),
        'flatstone_0': ('flatstone', [9], 'w', 26), 'flatstone_1': ('flatstone', [10], 'w', 24),
        'bones_0': ('bones', [12, 13, 24, 28], 'w', 36), 'bones_1': ('bones', [14, 15, 19, 20, 25, 29, 30], 'w', 32),
        'bones_2': ('bones', [16, 17, 26, 27], 'w', 30),
        'skull_0': ('skull', [21], 'w', 10), 'skull_1': ('skull', [22], 'w', 14), 'antlers_0': ('skull', [18, 23], 'w', 22),
        'tuft_0': ('tuft', [31], 'w', 14), 'tuft_1': ('tuft', [32], 'w', 14),
        'flowers_0': ('flowers', [33], 'w', 14), 'flowers_1': ('flowers', [34], 'w', 14), 'flowers_2': ('flowers', [35], 'w', 14),
        'mushrooms_0': ('mushrooms', [36, 38], 'w', 10), 'mushrooms_1': ('mushrooms', [37, 39], 'w', 10),
        'reeds_0': ('reeds', [40], 'w', 18), 'reeds_1': ('reeds', [41], 'w', 18),
        'bankrock_0': ('bankrock', [42], 'w', 22), 'bankrock_1': ('bankrock', [43], 'w', 18), 'bankrock_2': ('bankrock', [45], 'w', 16),
        'branch_0': ('branch', [44], 'w', 20),
    },
}


# The AI drew the conifers teal (hue ~75, sat ~140 in OpenCV HSV); the concept pines are
# olive dark green (hue ~44, sat ~75, measured on the terrain concept sheet). Remap foliage
# hue/saturation to the concept values, keeping each sprite's internal variation.
GREENER = {'conifer', 'young', 'leafy'}
CONCEPT_PINE_HUE, CONCEPT_PINE_SAT = 46, 78


def greener(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert('RGBA')).copy()
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV).astype(np.float32)
    leaf = (a[..., 3] > 0) & (hsv[..., 0] >= 30) & (hsv[..., 0] <= 115) & (hsv[..., 1] >= 25)
    if leaf.sum() < 10:
        return img
    hm, sm = np.median(hsv[..., 0][leaf]), np.median(hsv[..., 1][leaf])
    hsv[..., 0] = np.where(leaf, np.clip(CONCEPT_PINE_HUE + (hsv[..., 0] - hm) * 0.5, 0, 179), hsv[..., 0])
    hsv[..., 1] = np.where(leaf, np.clip(hsv[..., 1] * min(1.0, CONCEPT_PINE_SAT / sm), 0, 255), hsv[..., 1])
    a[..., :3] = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB)
    return Image.fromarray(a)


def blobs(rgba: np.ndarray) -> tuple[list, np.ndarray]:
    """find_sprites boxes (same numbering as --index) and a label image of the grouped blobs."""
    boxes = find_sprites(rgba, 12)
    solid = (rgba[..., 3] > 0).astype(np.uint8)
    closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    _, lab = cv2.connectedComponents(closed, connectivity=8)
    return boxes, lab


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for f in OUT.glob('*.png'):
        f.unlink()
    manifest: dict[str, list[str]] = {}
    made: list[Image.Image] = []
    for sheet, props in PROPS.items():
        rgba = key_green(Image.open(SRC / f'sheet-{sheet}.png'))
        boxes, lab = blobs(rgba)
        for name, (cat, idx, axis, size) in props.items():
            keep = np.zeros(lab.shape, bool)
            for i in idx:
                x0, y0, x1, y1 = boxes[i]
                ids, counts = np.unique(lab[y0:y1, x0:x1], return_counts=True)
                counts[ids == 0] = 0
                keep |= lab == ids[np.argmax(counts)]
            part = rgba.copy()
            part[..., 3] = np.where(keep, part[..., 3], 0)
            img = to_world(part, width=size) if axis == 'w' else to_world(part, height=size)
            if cat in GREENER:
                img = greener(img)
            save_png(img, OUT / f'{name}.png')
            manifest.setdefault(cat, []).append(name)
            made.append(img)
    (OUT / 'props.json').write_text(json.dumps(manifest, indent=1))
    # scale preview: hero first, then every prop, on a dark ground, 2x nearest
    hero = Image.open('assets/units/warrior/walk_S_0.png')
    items = [hero] + made
    W = 1400
    x = y = 8; row_h = 0; places = []
    for im in items:
        if x + im.width > W:
            x = 8; y += row_h + 8; row_h = 0
        places.append((x, y)); x += im.width + 8; row_h = max(row_h, im.height)
    sheet = Image.new('RGBA', (W, y + row_h + 8), (38, 44, 30, 255))
    for im, p in zip(items, places):
        sheet.alpha_composite(im.convert('RGBA'), p)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save('art/terrain/props-preview.png')
    print(len(made), 'props ->', OUT)


if __name__ == '__main__':
    main()
