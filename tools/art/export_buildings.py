"""Cuts the AI building sprites (art/env/src/<kind>-v3.png, green screen, NO ground plinth) into
assets/buildings/<kind>.png at a fixed scale (1 art px = 1 world px) and writes the per-kind
placement metadata assets/buildings/<kind>_meta.json.

v3 sources (see docs/ART-STANDARD.md, "Zgrade"): the v2 plinth was cut off by script
(art/buildings-pilot/b1_cut.py) and the wall bases cleaned by AI (castle, guild, blacksmith);
the lair is the script cut only; the tavern is new (concept/Fearbane Buildings Tavern Asset Sheet.png).
v2 sources stay in art/env/src for history.

Meta (all in world px; "anchor" in sprite px from the top-left):
  size        [w, h] of the sprite
  anchor      sprite pixel that sits on the building's world position (ground center of its lot)
  foot        nav footprint: iso diamond half extents around the position
  blockers    extra nav diamonds for props outside the walls: [{"pos": [x, y], "half": [hx, hy]}]
  door        ground point in front of the door, relative to the position (always walkable)
  ring        selection ring {"center": [x, y], "radii": [rx, ry]} relative to the position
  lot_half    half width of the building's lot, used for spacing between buildings
  wear        radius of the trampled ground painted around a placed building
The contact shadow at the wall base is drawn in game from "foot" (Building, CastShadow contact).

Kinds with a look per level are exported as <kind>_l<N> (LEVEL_KINDS; Building.art_key picks them).
New kinds are tone-matched to the game look (tools/art/tone_match.py, per kind in TONE).

Usage: python tools/art/export_buildings.py [kind...]   then python tools/art/export_lights.py
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, 'tools/art')
from slice_sheet import key_green, find_sprites  # noqa: E402
from tone_match import tone_match  # noqa: E402

# scale: world px per source px. anchor/door in source px. foot/blockers in world px.
# The kinds cut from v2 keep the v2 scale (same size as before). anchor = center of the wall-base
# diamond (midpoint of its left and right corners, from the cut lines in
# art/buildings-pilot/b1_cut.py); foot = the old 0.38 x 0.19 of the plinth width.
KINDS = {
    'castle': {'scale': 0.123396, 'anchor': (1000.0, 1341.0), 'door': (1240, 1600),
               'foot': (95.0, 47.5), 'lot': 250},
    'guild_warrior': {'scale': 0.107608, 'anchor': (945.0, 1302.0), 'door': (1290, 1430),
                      'foot': (81.7, 40.9), 'lot': 215},
    'blacksmith': {'scale': 0.100827, 'anchor': (980.0, 1295.0), 'door': (900, 1470),
                   'foot': (74.1, 37.0), 'lot': 195},
    'lair': {'scale': 0.119554, 'anchor': (1020.0, 1433.0), 'door': (1095, 1440),
             'foot': (85.5, 42.8), 'lot': 225},
    # New tavern from the concept: 235 px wide (reads in the same class as the guild).
    'tavern': {'width': 235, 'anchor': (1100.0, 1440.0), 'door': (1480, 1500),
               'foot': (62.0, 31.0), 'lot': 235,
               'blockers': [((-93.0, 9.0), (30.0, 16.0)),    # terrace: tables, fence, awning posts
                            ((78.0, -1.0), (13.0, 8.0))]},  # barrels
    # Old tavern (mirrored v2, plinth removed): alternative, not used in game.
    'tavern_old': {'scale': 0.108531, 'anchor': (878.0, 1332.0), 'door': (1284, 1420),
                   'foot': (81.7, 40.9), 'lot': 215, 'out': 'alt/tavern_old'},
}

# Kinds with a look per level (<kind>_l<N>, see Building.art_key): new sprites generated from
# the concepts (concept/Fearbane Buildings Concepts 2.png, Graveyard / Mountain Cave Building
# Concept), sources and prompts in art/buildings-new/. Sizes read right next to the castle
# (214x204), guild (202x157) and tavern (235x177): towers tall and narrow ('height'), the others
# ~guild size, level III a bit bigger than I.
# foot_src: footprint half extents in SOURCE px (converted with the sprite scale);
# tone: tools/art/tone_match.py settings (strength, lum, chroma, cast) toward the game look;
# main_only: drop detached blobs (AI leftovers) and keep only the largest connected part.
TONE = {
    'guard_tower': {'strength': 0.3},
    'marketplace': {'strength': 0.6},
    'guild_ranger': {'strength': 0.4},
    'cave': {'strength': 0.85, 'ref': 'buildings', 'cast': 0.3, 'sat': 0.6},   # the cave concept is too light
    'graveyard': None,                                     # stays dark as generated
}
LEVEL_KINDS = {
    'guard_tower_l1': {'height': 150, 'anchor': (1024, 1725), 'door': (1229, 1894), 'foot_src': (300, 150), 'lot': 100},
    'guard_tower_l2': {'height': 170, 'anchor': (1075, 1741), 'door': (896, 1715), 'foot_src': (420, 210), 'lot': 100,
                       'main_only': True},
    'guard_tower_l3': {'height': 190, 'anchor': (1024, 1536), 'door': (1459, 1638), 'foot_src': (600, 300), 'lot': 150},
    'marketplace_l1': {'width': 175, 'anchor': (1009, 1275), 'door': (1001, 1638), 'foot_src': (650, 325), 'lot': 185},
    'marketplace_l2': {'width': 200, 'anchor': (1024, 1382), 'door': (1229, 1280), 'foot_src': (750, 375), 'lot': 210},
    'marketplace_l3': {'width': 215, 'anchor': (1024, 1290), 'door': (1306, 1357), 'foot_src': (780, 390), 'lot': 225},
    'guild_ranger_l1': {'width': 170, 'anchor': (1024, 1306), 'door': (1485, 1715), 'foot_src': (650, 325), 'lot': 180},
    'guild_ranger_l2': {'width': 200, 'anchor': (1024, 1372), 'door': (1178, 1434), 'foot_src': (760, 380), 'lot': 210,
                        'main_only': True},
    'guild_ranger_l3': {'width': 215, 'anchor': (1050, 1178), 'door': (1280, 1485), 'foot_src': (760, 380), 'lot': 225},
    'graveyard_l1': {'width': 180, 'anchor': (1009, 1116), 'door': (1485, 1434), 'foot_src': (860, 430), 'lot': 190},
    'graveyard_l2': {'width': 205, 'anchor': (1009, 1254), 'door': (1408, 1434), 'foot_src': (840, 420), 'lot': 215},
    'graveyard_l3': {'width': 225, 'anchor': (1024, 1152), 'door': (1434, 1434), 'foot_src': (870, 435), 'lot': 235},
    'cave_l1': {'width': 170, 'anchor': (1034, 1265), 'door': (1331, 1434), 'foot_src': (780, 390), 'lot': 180},
    'cave_l2': {'width': 200, 'anchor': (1034, 1341), 'door': (1178, 1536), 'foot_src': (820, 410), 'lot': 210},
    'cave_l3': {'width': 225, 'anchor': (1034, 1331), 'door': (1024, 1485), 'foot_src': (800, 400), 'lot': 235},
    # Castle I Keep / II Castle / III Stronghold (art/castle-levels/): L2 is castle-v3 (the
    # established look, same anchor/door as 'castle') re-exported ~17% bigger, L1/L3 generated
    # from it. Every level keeps the Stronghold's lot and wear, so the town reserves room for the
    # castle to grow (Kingdom spacing and wear use the level-1 meta). 'castle' (old size) stays
    # only as the UI icon.
    'castle_l1': {'width': 215, 'anchor': (1020, 1470), 'door': (1560, 1720), 'foot_src': (820, 410), 'lot': 290},
    'castle_l2': {'width': 250, 'anchor': (1000, 1341), 'door': (1240, 1600), 'foot_src': (770, 385), 'lot': 290},
    'castle_l3': {'width': 280, 'anchor': (1015, 1320), 'door': (1275, 1470), 'foot_src': (850, 425), 'lot': 290},
}
for _k, _c in LEVEL_KINDS.items():
    _c.setdefault('tone', TONE.get(_k.rsplit('_l', 1)[0]))
KINDS.update(LEVEL_KINDS)


def main_part(rgba: np.ndarray) -> np.ndarray:
    """Keeps only the largest connected part (closed by 9 px, like find_sprites)."""
    a = (rgba[..., 3] > 0).astype(np.uint8)
    closed = cv2.morphologyEx(a, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(closed, 8)
    big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    out = rgba.copy()
    out[lab != big, 3] = 0
    return out


def crop(rgba: np.ndarray) -> tuple[int, int, int, int]:
    boxes = find_sprites(rgba, 40)
    # union of all blobs (smoke, flags may be detached)
    return (min(b[0] for b in boxes), min(b[1] for b in boxes),
            max(b[2] for b in boxes), max(b[3] for b in boxes))


def inside(p: np.ndarray, half: tuple) -> float:
    return abs(p[0]) / half[0] + abs(p[1]) / half[1]


def export(kind: str) -> None:
    cfg = KINDS[kind]
    rgba = key_green(Image.open(f'art/env/src/{kind}-v3.png'))
    if cfg.get('main_only'):
        rgba = main_part(rgba)
    x0, y0, x1, y1 = crop(rgba)
    spr = Image.fromarray(rgba[y0:y1, x0:x1])
    if cfg.get('height'):
        w = round(spr.width * cfg['height'] / spr.height)
    else:
        w = cfg.get('width') or round((x1 - x0) * cfg['scale'])
    h = round(spr.height * w / spr.width)
    s = w / spr.width
    spr = spr.resize((w, h), Image.LANCZOS)
    a = np.asarray(spr.getchannel('A'))
    spr.putalpha(Image.fromarray(np.where(a >= 110, 255, 0).astype(np.uint8)))
    if cfg.get('tone'):
        spr = Image.fromarray(tone_match(np.asarray(spr), **cfg['tone']))
    out = cfg.get('out', kind)
    os.makedirs(os.path.dirname(f'assets/buildings/{out}.png'), exist_ok=True)
    spr.save(f'assets/buildings/{out}.png')

    anchor = np.array([(cfg['anchor'][0] - x0) * s, (cfg['anchor'][1] - y0) * s])
    foot = cfg['foot'] if 'foot' in cfg else (round(cfg['foot_src'][0] * s, 1), round(cfg['foot_src'][1] * s, 1))
    blockers = [{'pos': list(p), 'half': list(hf)} for p, hf in cfg.get('blockers', [])]
    # Door: the painted door threshold, pushed toward the viewer (down) until it is clear of the
    # footprint (with a margin), so heroes can always reach it.
    door = np.array([(cfg['door'][0] - cfg['anchor'][0]) * s, (cfg['door'][1] - cfg['anchor'][1]) * s])
    while inside(door, (foot[0] + 12, foot[1] + 8)) < 1.0:
        door = door + np.array([0.0, 1.0])
    # Ring: around the footprint and the prop blockers.
    xs = [-foot[0], foot[0]] + [b['pos'][0] + sg * b['half'][0] for b in blockers for sg in (-1, 1)]
    ys = [-foot[1], foot[1]] + [b['pos'][1] + sg * b['half'][1] for b in blockers for sg in (-1, 1)]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    rx = (max(xs) - min(xs)) / 2 + 16
    meta = {
        'size': [w, h],
        'anchor': [round(float(anchor[0]), 1), round(float(anchor[1]), 1)],
        'foot': list(foot),
        'blockers': blockers,
        'door': [round(float(door[0]), 1), round(float(door[1]), 1)],
        'ring': {'center': [round(cx, 1), round(cy, 1)], 'radii': [round(rx, 1), round(rx * 0.5, 1)]},
        'lot_half': cfg['lot'] / 2,
        'wear': round(0.7 * cfg['lot'], 1),
    }
    with open(f'assets/buildings/{out}_meta.json', 'w') as f:
        json.dump(meta, f, indent=1)
    print(out, spr.size, 'anchor', meta['anchor'], 'door', meta['door'])


if __name__ == '__main__':
    for k in sys.argv[1:] or KINDS:
        export(k)
