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
from tone_match import tone_match  # noqa: E402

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
    # 2026-11-29 terrain enrichment (lit from the front-right, see ART-STANDARD.md)
    'veg': {
        'fern_0': ('fern', [4], 'w', 22), 'fern_1': ('fern', [5], 'w', 26), 'fern_2': ('fern', [6], 'w', 26),
        'tallgrass_0': ('tallgrass', [7, 0, 1, 2, 3, 8], 'h', 22), 'tallgrass_1': ('tallgrass_dry', [9], 'h', 24),
        'clover_0': ('clover', [10], 'w', 18),
        'flowers_3': ('flowers', [11], 'w', 14), 'flowers_4': ('flowers', [12, 13], 'w', 14),
        'flowers_5': ('flowers', [14], 'w', 13), 'flowers_6': ('poppies', [15], 'w', 14),
        'thistle_0': ('thistle', [16], 'h', 18), 'thistle_1': ('thistle', [17], 'h', 20),
        'shrub_0': ('shrub', [18], 'w', 24), 'shrub_1': ('shrub', [19], 'w', 26), 'shrub_2': ('shrub_autumn', [20], 'w', 24),
        'moss_0': ('moss', [21, 23, 24], 'w', 42), 'moss_1': ('moss', [22], 'w', 44),
        'sapling_0': ('sapling', [25], 'h', 46), 'sapling_1': ('sapling', [26], 'h', 50),
        'sapling_2': ('sapling', [27], 'h', 52), 'sapling_3': ('sapling_autumn', [28], 'h', 48),
        'sapling_4': ('sapling_pine', [29], 'h', 36), 'sapling_5': ('sapling_pine', [30], 'h', 30),
        'bramble_0': ('bramble', [31], 'w', 38), 'bramble_1': ('bramble', [32], 'w', 42),
        'nettle_0': ('weeds', [33], 'h', 20), 'heather_0': ('weeds', [34], 'w', 22),
    },
    'nature': {
        'log_1': ('log', [0], 'w', 56), 'log_2': ('log', [1], 'w', 52), 'log_3': ('log', [2], 'w', 34),
        'stump_1': ('stump', [3], 'w', 30), 'stump_2': ('stump', [4], 'w', 20),
        'mossrock_0': ('mossrock', [5], 'w', 58), 'mossrock_1': ('mossrock', [6], 'w', 42),
        'mossrock_2': ('mossrock', [7], 'w', 32), 'mossrock_3': ('mossrock', [8], 'w', 22),
        'mossrock_4': ('mossrock', [9], 'w', 16),
        'pebbles_0': ('pebbles', [13, 14, 21], 'w', 14), 'pebbles_1': ('pebbles', [18, 11, 22, 10], 'w', 18),
        'pebbles_2': ('pebbles', [12, 20, 15, 19], 'w', 16),
        'flatstone_2': ('flatstone', [16], 'w', 22), 'flatstone_3': ('flatstone', [17], 'w', 24),
        'mushrooms_2': ('mushrooms', [26, 32], 'w', 12), 'mushrooms_3': ('mushrooms', [27, 33, 34], 'w', 12),
        'mushrooms_4': ('mushrooms', [28], 'w', 11),
        'fairyring_0': ('fairyring', [24, 25, 29, 30, 35, 36, 37, 38, 39], 'w', 26),
        'twigs_0': ('twigs', [23, 31], 'w', 26), 'twigs_1': ('twigs', [40, 41], 'w', 26),
        'leaves_0': ('leaves', [42, 43, 47, 48], 'w', 30),
        'bone_0': ('bone', [44], 'w', 14), 'hide_0': ('hide', [45], 'w', 30), 'cairn_0': ('cairn', [46], 'h', 24),
    },
    'village': {
        'fence_0': ('fence_up', [0], 'w', 48), 'fence_1': ('fence_down', [1], 'w', 48),
        'fence_2': ('fence_broken', [2], 'w', 20), 'fence_3': ('fence_broken', [4], 'w', 16),
        'signpost_0': ('signpost', [3], 'h', 34),
        'cart_0': ('cart', [5], 'w', 50), 'well_0': ('well', [6], 'h', 50),
        'haystack_0': ('haystack', [7], 'w', 44), 'haybale_0': ('haybale', [8], 'w', 24),
        'barrels_0': ('barrels', [9], 'w', 22), 'crates_0': ('crates', [10], 'w', 26),
        'woodpile_0': ('woodpile', [11], 'w', 28), 'sacks_0': ('sacks', [12], 'w', 20),
        'campfire_0': ('campfire', [13], 'w', 28), 'campfire_1': ('campfire_ember', [14], 'w', 28),
        'trough_0': ('trough', [15], 'w', 30), 'wheelbarrow_0': ('wheelbarrow', [16], 'w', 28),
        'milestone_0': ('milestone', [17], 'h', 18), 'wheel_0': ('wheel', [19], 'w', 22),
        'chopblock_0': ('chopblock', [20], 'w', 22),
    },
    'water': {
        'lily_0': ('lily', [4, 7], 'w', 30), 'lily_1': ('lily', [0, 1, 8, 9], 'w', 30),
        'lily_2': ('lily', [5, 2, 10], 'w', 30), 'lily_3': ('lily', [6, 3, 11], 'w', 28),
        'reeds_2': ('reeds', [12], 'h', 30), 'reeds_3': ('reeds', [13], 'h', 30), 'reeds_4': ('reeds', [14], 'h', 26),
        'rushes_0': ('rushes', [15], 'h', 18), 'rushes_1': ('rushes', [16], 'h', 14), 'rushes_2': ('rushes', [35], 'h', 22),
        'wetstone_0': ('bankrock', [17], 'w', 18), 'wetstone_1': ('bankrock', [18], 'w', 22),
        'wetstone_2': ('bankrock', [19], 'w', 16), 'wetstone_3': ('bankrock', [20], 'w', 20),
        'stepstones_0': ('stepstones', [21, 22], 'w', 26),
        'puddle_0': ('puddle', [29, 25], 'w', 24), 'puddle_1': ('puddle', [26, 30], 'w', 32),
        'puddle_2': ('puddle', [27, 24, 31], 'w', 44), 'puddle_3': ('puddle', [28, 23, 32], 'w', 56),
        'driftwood_0': ('driftwood', [33], 'w', 40), 'mooring_0': ('mooring', [34], 'h', 26),
    },
    # 2026-11-29 biomes (graveyard, mountain cave, swamp; docs/ART-STANDARD.md "Biomi")
    'graveyard': {
        'tomb_0': ('tomb', [0], 'h', 30), 'tomb_1': ('tomb', [1], 'h', 34), 'tomb_2': ('tomb', [2], 'h', 34),
        'tomb_3': ('tomb', [3], 'h', 30), 'tomb_4': ('tomb', [4], 'h', 22),
        'crypt_0': ('crypt', [5], 'w', 84), 'cryptwall_0': ('cryptwall', [6], 'w', 62),
        'coffin_0': ('coffin', [7], 'w', 38), 'grave_0': ('grave', [8, 9, 10], 'w', 46),
        'ironfence_0': ('ironfence_down', [11], 'w', 52), 'ironfence_1': ('ironfence_up', [12], 'w', 52),
        'ironfence_2': ('ironfence_broken', [13], 'w', 42), 'gatepost_0': ('gatepost', [14], 'h', 40),
        'candles_0': ('candles', [18], 'w', 11), 'candles_1': ('candles', [19], 'w', 13), 'candles_2': ('candles', [24], 'w', 11),
        'skullpile_0': ('skullpile', [20], 'w', 22), 'skullpile_1': ('skullpile', [25], 'w', 22),
        'heather_1': ('heather', [34], 'w', 24), 'heather_2': ('heather', [35], 'w', 26),
        'deadgrass_0': ('deadgrass', [36], 'w', 20), 'deadgrass_1': ('deadgrass', [37], 'w', 22),
        'deadleaves_0': ('deadleaves', [38], 'w', 30),
    },
    'mountain': {
        'crag_0': ('crag', [0], 'w', 70),
        'stalagmite_0': ('stalagmite', [1], 'h', 54), 'stalagmite_1': ('stalagmite', [2], 'h', 58),
        'stalagmite_2': ('stalagmite_s', [3], 'h', 16),
        'rockblock_0': ('rockblock', [6], 'w', 60), 'rockblock_1': ('rockblock', [7], 'w', 56),
        'rockblock_2': ('rockblock', [8], 'w', 40), 'rockblock_3': ('rockblock', [9], 'w', 24),
        'rockslab_0': ('rockslab', [10], 'w', 48),
        'crystals_0': ('crystals', [11], 'w', 18), 'crystals_1': ('crystals', [12], 'w', 18), 'crystals_2': ('crystals', [13], 'w', 15),
        'cavemush_0': ('cavemush', [14], 'w', 14), 'cavemush_1': ('cavemush', [15], 'w', 14), 'cavemush_2': ('cavemush', [16], 'w', 12),
        'rubble_0': ('rubble', [20], 'w', 40), 'rubble_1': ('rubble', [21], 'w', 32), 'rubble_2': ('rubble', [23], 'w', 24),
        'scree_0': ('scree', [24, 29], 'w', 30), 'scree_1': ('scree', [25, 30, 27], 'w', 24),
        'cavebones_0': ('bones', [32, 33], 'w', 34),
        'mtshrub_0': ('mtshrub', [34], 'w', 22), 'deadbranch_0': ('deadbranch', [35], 'w', 40),
    },
    'swamp': {
        'cattails_0': ('cattails', [0], 'h', 36), 'cattails_1': ('cattails', [1], 'h', 33), 'cattails_2': ('cattails', [2], 'h', 30),
        'marshgrass_0': ('marshgrass', [4], 'h', 15), 'marshgrass_1': ('marshgrass', [5], 'h', 14),
        'boglily_0': ('boglily', [8], 'w', 34), 'boglily_1': ('boglily', [9], 'w', 30),
        'boglily_2': ('boglily', [6], 'w', 26), 'boglily_3': ('boglily', [10], 'w', 16),
        'duckweed_0': ('duckweed', [7], 'w', 30), 'duckweed_1': ('duckweed', [11], 'w', 24),
        'rotlog_0': ('rotlog', [12], 'w', 58), 'rotlog_1': ('rotlog', [13], 'w', 52),
        'rotstump_0': ('rotstump', [14], 'w', 40), 'roots_0': ('roots', [15], 'w', 42),
        'planks_0': ('planks', [16], 'w', 56), 'planks_1': ('planks', [17], 'w', 56), 'planks_2': ('planks', [18], 'w', 42),
        'boglantern_0': ('boglantern', [19], 'h', 44), 'boglantern_1': ('boglantern', [20], 'h', 42),
        'totem_0': ('totem', [21], 'h', 40),
        'swampmush_0': ('swampmush', [22], 'w', 18), 'swampmush_1': ('swampmush', [23], 'w', 14), 'swampmush_2': ('swampmush', [24], 'w', 12),
        'bogstone_0': ('bogstone', [25], 'w', 26), 'bogskull_0': ('bogskull', [28, 29, 30], 'w', 26),
    },
    'biome_trees': {
        'gravetree_0': ('gravetree', [0], 'h', 106), 'gravetree_1': ('gravetree', [1], 'h', 96),
        'gravetree_2': ('gravetree', [2], 'h', 100), 'gravetree_3': ('gravetree', [3], 'h', 74),
        'swamptree_0': ('swamptree', [4], 'h', 120), 'swamptree_1': ('swamptree', [5], 'h', 110),
        'swamptree_2': ('swamptree', [6], 'h', 118), 'swamptree_3': ('swamptree', [7], 'h', 92),
    },
}

# Sheets drawn brighter than the game: one tone_match over the whole sheet (all props of a
# sheet keep their relative values), see docs/ART-STANDARD.md "Tone match".
TONE = {
    'veg': dict(strength=0.55, ref='terrain', sat=0.95),
    'nature': dict(strength=0.65, ref='terrain', sat=0.85),
    'village': dict(strength=0.45, ref='terrain', sat=0.9),
    'water': dict(strength=0.5, ref='terrain', sat=0.85),
    # Biome sheets: the concepts have a purple haze (graveyard) and light stone (cave).
    'graveyard': dict(strength=0.6, ref='terrain', sat=0.8),
    'mountain': dict(strength=0.7, ref='terrain', sat=0.7),
    'swamp': dict(strength=0.55, ref='terrain', sat=0.85),
    'biome_trees': dict(strength=0.55, ref='terrain', sat=0.85),
}
# RGB gain after the tone match: plants sit near the value of the old bushes and pines
# (Lab L ~15-20), stones a little brighter.
GAIN = {'veg': 0.92, 'nature': 0.85, 'village': 0.88, 'water': 0.85,
        'graveyard': 0.85, 'mountain': 0.8, 'swamp': 0.85, 'biome_trees': 0.85}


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
        if sheet in TONE:
            rgba = tone_match(rgba, **TONE[sheet])
            rgba[..., :3] = np.clip(rgba[..., :3].astype(np.float32) * GAIN[sheet], 0, 255).astype(np.uint8)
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
