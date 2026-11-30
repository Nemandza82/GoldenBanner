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
import re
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
               # painted chimney smoke is erased (rows above y=31, x 115-175 of the output) and
               # replaced by animated smoke (scripts/building_smoke.gd) at the chimney mouth
               'smoke': {'clear': (115, 0, 175, 31), 'points': [(135, 30)]},
               'blockers': [((-93.0, 9.0), (30.0, 16.0)),    # terrace: tables, fence, awning posts
                            ((78.0, -1.0), (13.0, 8.0))]},  # barrels
    # Old tavern (mirrored v2, plinth removed): alternative, not used in game.
    'tavern_old': {'scale': 0.108531, 'anchor': (878.0, 1332.0), 'door': (1284, 1420),
                   'foot': (81.7, 40.9), 'lot': 215, 'out': 'alt/tavern_old'},
}

# Kinds with a look per level (<kind>_l<N>, see Building.art_key): new sprites generated from
# the concepts (concept/Fearbane Buildings Concept Sheet 2.png, Graveyard / Mountain Cave Building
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
    'cave': {'strength': 0.4},   # was 0.85 (ref buildings, sat 0.6) for the old, too light cave; flattened it
    'graveyard': None,                                     # stays dark as generated
    # content batch 3 (art/buildings-c3/): hero buildings, lairs with 4 stages, boss habitats
    'temple': {'strength': 0.4}, 'wizard_tower': {'strength': 0.4}, 'guild_knight': {'strength': 0.4},
    'guild_berserker': {'strength': 0.4}, 'monastery': {'strength': 0.4},
    'wyvern_roost': {'strength': 0.4}, 'sacred_grove': {'strength': 0.5, 'sat': 0.8},
    'swamp_lair': {'strength': 0.4}, 'bog_mother_lair': {'strength': 0.4},
    'wolf_king_den': {'strength': 0.4}, 'bandit_lord_hold': {'strength': 0.4},
    'bone_abbot_abbey': {'strength': 0.3},
    'dragon_lair': {'strength': 0.5, 'glow': True},     # lava glow kept out of the match (emissive)
}
LEVEL_KINDS = {
    'guard_tower_l1': {'height': 150, 'anchor': (1024, 1725), 'door': (1229, 1894), 'foot_src': (300, 150), 'lot': 100},
    'guard_tower_l2': {'height': 170, 'anchor': (1075, 1741), 'door': (896, 1715), 'foot_src': (420, 210), 'lot': 100,
                       'main_only': True},
    'guard_tower_l3': {'height': 190, 'anchor': (1024, 1536), 'door': (1459, 1638), 'foot_src': (600, 300), 'lot': 150},
    # Marketplace (2026-11-29): the old beige tent (l1) dropped, old l2/l3 moved down, l3 = new trade hall.
    'marketplace_l1': {'width': 180, 'anchor': (1024, 1382), 'door': (1229, 1280), 'foot_src': (750, 375), 'lot': 235,
                       'smoke': {'points_src': [(1519, 345)]}},
    'marketplace_l2': {'width': 200, 'anchor': (1024, 1290), 'door': (1306, 1357), 'foot_src': (780, 390), 'lot': 235},
    'marketplace_l3': {'width': 225, 'anchor': (1020, 1332), 'door': (1260, 1532), 'foot_src': (802, 401), 'lot': 235,
                       'smoke': {'points_src': [(1155, 280)]}},
    # Rangers' guild (2026-11-29, art/old-levels/): the old plain cabin (l1) is dropped
    # (art/env/src/old/), the Lodge and Hall moved down to l1/l2, l3/l4 generated from the Hall.
    # Every level keeps the l4 lot.
    'guild_ranger_l1': {'width': 180, 'anchor': (1024, 1372), 'door': (1178, 1434), 'foot_src': (760, 380), 'lot': 255,
                        'main_only': True},
    'guild_ranger_l2': {'width': 205, 'anchor': (1050, 1178), 'door': (1280, 1485), 'foot_src': (760, 380), 'lot': 255},
    'guild_ranger_l3': {'width': 225, 'anchor': (1060, 1346), 'door': (1287, 1535), 'foot_src': (757, 379), 'lot': 255},
    'guild_ranger_l4': {'width': 245, 'anchor': (1039, 1456), 'door': (1270, 1649), 'foot_src': (770, 385), 'lot': 255},
    'graveyard_l1': {'width': 180, 'anchor': (1009, 1116), 'door': (1485, 1434), 'foot_src': (860, 430), 'lot': 190},
    'graveyard_l2': {'width': 205, 'anchor': (1009, 1254), 'door': (1408, 1434), 'foot_src': (840, 420), 'lot': 215},
    'graveyard_l3': {'width': 225, 'anchor': (1024, 1152), 'door': (1434, 1434), 'foot_src': (870, 435), 'lot': 235},
    # cave I/II regenerated 2026-11-30 (finer pixel density, art/cave-fix/), III = old source with the
    # two hammer banners removed by script (art/cave-fix/unflag.py)
    'cave_l1': {'width': 170, 'anchor': (1032, 1202), 'door': (1264, 1394), 'foot_src': (771, 386), 'lot': 180,
                'main_only': True},
    'cave_l2': {'width': 200, 'anchor': (1044, 1388), 'door': (1265, 1572), 'foot_src': (736, 368), 'lot': 210,
                'main_only': True},
    'cave_l3': {'width': 225, 'anchor': (1044, 1370), 'door': (1265, 1554), 'foot_src': (736, 368), 'lot': 235,
                'main_only': True},
    # Castle I Keep / II Castle / III Stronghold (art/castle-levels/): L2 is castle-v3 (the
    # established look, same anchor/door as 'castle') re-exported ~17% bigger, L1/L3 generated
    # from it. Every level keeps the Stronghold's lot and wear, so the town reserves room for the
    # castle to grow (Kingdom spacing and wear use the level-1 meta). 'castle' (old size) stays
    # only as the UI icon.
    'castle_l1': {'width': 215, 'anchor': (1020, 1470), 'door': (1560, 1720), 'foot_src': (820, 410), 'lot': 290},
    'castle_l2': {'width': 250, 'anchor': (1000, 1341), 'door': (1240, 1600), 'foot_src': (770, 385), 'lot': 290},
    'castle_l3': {'width': 280, 'anchor': (1015, 1320), 'door': (1275, 1470), 'foot_src': (850, 425), 'lot': 290},
    # Content batch 3 (art/buildings-c3/: crops.py, make_prompts.py, gen.py, measure.py, entries.py):
    # hero buildings I-IV (concept/Fearbane Buildings Concept Sheet 3/4), lairs I-III + IV boss-map
    # version (Habitats Concept Sheet, Swamp Concept Compendium), Bog Mother's Lair I-IV and the boss
    # habitats (Habitats Concept Boss Board). Generated by art/buildings-c3/entries.py; hero
    # buildings keep the level-IV lot on every level (room to grow, like the castle).
    # BEGIN content3
    'temple_l1': {'width': 170, 'anchor': (1004, 1238), 'door': (1193, 1396), 'foot_src': (632, 316), 'lot': 245, 'main_only': True},
    'temple_l2': {'width': 195, 'anchor': (980, 1412), 'door': (1179, 1578), 'foot_src': (664, 332), 'lot': 245, 'main_only': True},
    'temple_l3': {'width': 215, 'anchor': (992, 1496), 'door': (1208, 1677), 'foot_src': (722, 361), 'lot': 245, 'main_only': True},
    'temple_l4': {'width': 235, 'anchor': (1046, 1559), 'door': (1271, 1747), 'foot_src': (750, 375), 'lot': 245, 'main_only': True},
    'wizard_tower_l1': {'width': 165, 'anchor': (1096, 1318), 'door': (1289, 1479), 'foot_src': (644, 322), 'lot': 240, 'main_only': True},
    'wizard_tower_l2': {'width': 190, 'anchor': (1036, 1233), 'door': (1225, 1390), 'foot_src': (629, 314), 'lot': 240, 'main_only': True},
    'wizard_tower_l3': {'width': 210, 'anchor': (1032, 1496), 'door': (1246, 1675), 'foot_src': (714, 357), 'lot': 240, 'main_only': True},
    'wizard_tower_l4': {'width': 230, 'anchor': (998, 1319), 'door': (1224, 1507), 'foot_src': (753, 376), 'lot': 240, 'main_only': True},
    # Knights' / berserkers' guild (2026-11-29, art/old-levels/): the weak level I (open shed, hut) is
    # dropped, old II-IV moved down to I-III, IV generated from the old IV (make_prompts.py).
    'guild_knight_l1': {'width': 180, 'anchor': (1044, 1468), 'door': (1284, 1667), 'foot_src': (797, 399), 'lot': 255, 'main_only': True},
    'guild_knight_l2': {'width': 205, 'anchor': (1059, 1418), 'door': (1280, 1602), 'foot_src': (736, 368), 'lot': 255, 'main_only': True},
    'guild_knight_l3': {'width': 225, 'anchor': (1005, 1327), 'door': (1216, 1503), 'foot_src': (703, 352), 'lot': 255, 'main_only': True},
    'guild_knight_l4': {'width': 245, 'anchor': (1024, 1597), 'door': (1680, 1730), 'foot_src': (800, 400), 'lot': 255},
    'guild_berserker_l1': {'width': 180, 'anchor': (1044, 1181), 'door': (1270, 1370), 'foot_src': (754, 377), 'lot': 255, 'main_only': True},
    'guild_berserker_l2': {'width': 205, 'anchor': (1044, 1504), 'door': (1282, 1702), 'foot_src': (794, 397), 'lot': 255, 'main_only': True},
    'guild_berserker_l3': {'width': 225, 'anchor': (1000, 1504), 'door': (1235, 1700), 'foot_src': (786, 393), 'lot': 255, 'main_only': True},
    'guild_berserker_l4': {'width': 245, 'anchor': (1004, 1674), 'door': (1434, 1680), 'foot_src': (789, 395), 'lot': 255},
    'monastery_l1': {'width': 170, 'anchor': (1020, 1184), 'door': (1232, 1362), 'foot_src': (709, 355), 'lot': 250, 'main_only': True},
    'monastery_l2': {'width': 200, 'anchor': (1044, 1591), 'door': (1257, 1769), 'foot_src': (709, 355), 'lot': 250, 'main_only': True},
    'monastery_l3': {'width': 220, 'anchor': (1020, 1474), 'door': (1240, 1657), 'foot_src': (735, 367), 'lot': 250, 'main_only': True},
    'monastery_l4': {'width': 240, 'anchor': (1024, 1495), 'door': (1256, 1688), 'foot_src': (773, 386), 'lot': 250, 'main_only': True},
    'wyvern_roost_l1': {'width': 175, 'anchor': (1004, 1506), 'door': (1226, 1690), 'foot_src': (740, 370), 'lot': 185, 'main_only': True},
    'wyvern_roost_l2': {'width': 200, 'anchor': (1016, 1648), 'door': (1250, 1844), 'foot_src': (779, 390), 'lot': 210, 'main_only': True},
    'wyvern_roost_l3': {'width': 225, 'anchor': (959, 1639), 'door': (1180, 1824), 'foot_src': (738, 369), 'lot': 235, 'main_only': True},
    'wyvern_roost_l4': {'width': 245, 'anchor': (1003, 1528), 'door': (1224, 1712), 'foot_src': (736, 368), 'lot': 255, 'main_only': True},
    'sacred_grove_l1': {'width': 180, 'anchor': (998, 1529), 'door': (1193, 1691), 'foot_src': (650, 325), 'lot': 190, 'main_only': True},
    'sacred_grove_l2': {'width': 205, 'anchor': (1000, 1358), 'door': (1216, 1538), 'foot_src': (720, 360), 'lot': 215, 'main_only': True},
    'sacred_grove_l3': {'width': 225, 'anchor': (1027, 1600), 'door': (1245, 1782), 'foot_src': (728, 364), 'lot': 235, 'main_only': True},
    'sacred_grove_l4': {'width': 245, 'anchor': (1049, 1610), 'door': (1291, 1811), 'foot_src': (806, 403), 'lot': 255, 'main_only': True},
    'swamp_lair_l1': {'width': 170, 'anchor': (1024, 1474), 'door': (1261, 1633), 'foot_src': (635, 317), 'lot': 180, 'main_only': True},
    'swamp_lair_l2': {'width': 200, 'anchor': (1010, 1495), 'door': (1236, 1645), 'foot_src': (600, 300), 'lot': 210, 'main_only': True},
    'swamp_lair_l3': {'width': 225, 'anchor': (977, 1331), 'door': (1194, 1512), 'foot_src': (723, 362), 'lot': 235, 'main_only': True},
    'swamp_lair_l4': {'width': 245, 'anchor': (1024, 1342), 'door': (1238, 1522), 'foot_src': (716, 358), 'lot': 255, 'main_only': True},
    'bog_mother_lair_l1': {'width': 170, 'anchor': (1028, 1169), 'door': (1255, 1358), 'foot_src': (756, 378), 'lot': 180, 'main_only': True},
    'bog_mother_lair_l2': {'width': 200, 'anchor': (1042, 1285), 'door': (1270, 1475), 'foot_src': (762, 381), 'lot': 210, 'main_only': True},
    'bog_mother_lair_l3': {'width': 225, 'anchor': (1028, 1349), 'door': (1260, 1542), 'foot_src': (772, 386), 'lot': 235, 'main_only': True},
    'bog_mother_lair_l4': {'width': 255, 'anchor': (1024, 1371), 'door': (1261, 1569), 'foot_src': (793, 397), 'lot': 265, 'main_only': True},
    'wolf_king_den': {'width': 255, 'anchor': (1031, 1410), 'door': (1245, 1588), 'foot_src': (713, 356), 'lot': 265, 'main_only': True},
    'bandit_lord_hold': {'width': 260, 'anchor': (995, 1365), 'door': (1227, 1558), 'foot_src': (774, 387), 'lot': 270, 'main_only': True},
    'bone_abbot_abbey': {'width': 250, 'anchor': (1029, 1412), 'door': (1268, 1611), 'foot_src': (797, 398), 'lot': 260, 'main_only': True},
    'dragon_lair': {'width': 260, 'anchor': (1029, 1499), 'door': (1269, 1700), 'foot_src': (802, 401), 'lot': 270, 'main_only': True},
    # END content3
    # Warriors' guild, tavern, blacksmith per level (2026-11-29, art/old-levels/): l2 is the established
    # sprite (same source, anchor, door, foot and size as the single-look kind), the other levels are
    # generated from it. Every level keeps the top level's lot. blockers_src: prop diamonds in source px
    # relative to the anchor. The single-look kinds above stay for icons and placeholders.
    # BEGIN old-levels
    'guild_warrior_l1': {'width': 185, 'anchor': (945.0, 1302.0), 'door': (1290, 1430), 'foot_src': (759, 380), 'lot': 260},
    'guild_warrior_l2': {'width': 210, 'anchor': (946, 1272), 'door': (1259, 1378), 'foot_src': (830, 415), 'lot': 260},
    'guild_warrior_l3': {'width': 230, 'anchor': (969, 1408), 'door': (1283, 1400), 'foot_src': (800, 400), 'lot': 260},
    'guild_warrior_l4': {'width': 250, 'anchor': (1028, 1514), 'door': (1280, 1530), 'foot_src': (800, 400), 'lot': 260},
    # tavern (fixed 2026-11-29 per the level-I rule): l1 = the established tavern at 0.9x, l2/l3 = the
    # former l3/l4, l4 = grand inn generated from the former l4 (painted without smoke)
    # l1 at the established size (235): at 0.9x the resampled door lantern merged with its painted
    # wall glow into one big jagged group that the torch shader animated as a small fire
    'tavern_l1': {'width': 235, 'anchor': (1100.0, 1440.0), 'door': (1480, 1500), 'foot': (62.0, 31.0), 'lot': 290,
                  'smoke': {'clear': (115, 0, 175, 31), 'points': [(135, 30)]},
                  'blockers': [((-93.0, 9.0), (30.0, 16.0)), ((78.0, -1.0), (13.0, 8.0))]},
    'tavern_l2': {'width': 240, 'anchor': (1084, 1425), 'door': (1464, 1485), 'foot_src': (560, 280), 'lot': 290,
                  'smoke': {'points_src': [(1184, 500)]},
                  'blockers_src': [((-797, 50), (246, 120)), ((-101, 275), (130, 70)), ((677, -73), (90, 60))]},
    'tavern_l3': {'width': 260, 'anchor': (1084, 1374), 'door': (1464, 1434), 'foot_src': (680, 340), 'lot': 290,
                  'smoke': {'points_src': [(1362, 184)]},
                  'blockers_src': [((-797, 141), (246, 120)), ((677, -2), (90, 60))]},
    'tavern_l4': {'width': 285, 'anchor': (1095, 1410), 'door': (1475, 1470), 'foot_src': (720, 360), 'lot': 290,
                  'smoke': {'points_src': [(1362, 180), (328, 85)]},
                  'blockers_src': [((-583, 146), (470, 235)), ((687, -17), (90, 60))]},
    'blacksmith_l1': {'width': 155, 'anchor': (1031, 1241), 'door': (1246, 1420), 'foot_src': (716, 358), 'lot': 220},
    'blacksmith_l2': {'scale': 0.100827, 'anchor': (980.0, 1295.0), 'door': (900, 1470), 'foot': (74.1, 37.0), 'lot': 220},
    'blacksmith_l3': {'width': 210, 'anchor': (1022, 1325), 'door': (1250, 1516), 'foot_src': (763, 381), 'lot': 220},
    # END old-levels
}
for _k, _c in LEVEL_KINDS.items():
    _c.setdefault('tone', TONE.get(re.sub(r'_l\d+$', '', _k)))
KINDS.update(LEVEL_KINDS)

# Pole flags (pennants against the sky) waved in game by scripts/building_flags.gd. Per exported key:
# [(cloth rect (x0, y0, x1, y1), pole point (x, y))] in OUTPUT sprite px (proposed by
# tools/art/flags_detect.py, checked by eye; the top of the pole is where the cloth is attached).
# The export cuts the cloth (opaque pixels of the rect grown by 1 px, the pole column excluded) out of
# the sprite into <key>_flags.png and writes meta "flags". Hanging wall banners stay painted.
FLAGS = {
    'guard_tower_l1': [((46, 4, 77, 15), (45, 4))],
    'guard_tower_l2': [((43, 4, 72, 15), (42, 4))],
    'guard_tower_l3': [((92, 5, 125, 16), (91, 5))],
    'castle_l1': [((109, 3, 133, 14), (108, 3))],
    'castle_l3': [((181, 2, 192, 7), (179, 2)), ((255, 40, 266, 46), (254, 40)), ((26, 44, 37, 50), (25, 44))],
    'guild_warrior': [((97, 7, 121, 21), (95, 7))],
    'guild_warrior_l1': [((89, 7, 111, 19), (87, 7))],
    'guild_warrior_l2': [((96, 7, 119, 20), (94, 7))],
    'guild_warrior_l3': [((38, 7, 54, 17), (36, 7)), ((105, 12, 132, 27), (103, 12)), ((201, 6, 219, 15), (200, 6))],
    'guild_warrior_l4': [((42, 8, 59, 18), (40, 8)), ((112, 13, 141, 28), (110, 13))],
    'guild_knight_l2': [((129, 3, 147, 12), (128, 3)), ((37, 15, 55, 24), (36, 15))],
    'guild_knight_l3': [((148, 6, 172, 17), (147, 6)), ((43, 17, 66, 28), (42, 17)), ((201, 44, 225, 55), (200, 44))],
    'guild_knight_l4': [((52, 18, 76, 32), (51, 18)), ((209, 44, 230, 55), (208, 44)), ((224, 106, 243, 116), (223, 106))],
    'guild_ranger_l3': [((30, 4, 54, 16), (28, 4))],
    'guild_ranger_l4': [((27, 1, 50, 14), (26, 1)), ((212, 1, 235, 14), (211, 1))],
    'tavern_l4': [((251, 10, 272, 21), (250, 10))],
    'marketplace_l2': [((89, 7, 112, 20), (88, 7))],
    'marketplace_l3': [((185, 4, 205, 13), (184, 4))],
    'wizard_tower_l4': [((58, 6, 78, 16), (56, 6)), ((202, 30, 222, 40), (200, 30))],
    'wyvern_roost_l4': [((176, 0, 196, 10), (175, 0)), ((89, 18, 108, 26), (88, 18))],
}


def cut_flags(spr: Image.Image, flags: list) -> tuple[Image.Image, Image.Image, list]:
    """Moves the flag cloth pixels into a separate layer. Returns (sprite, flags layer, meta list)."""
    arr = np.array(spr)
    layer = np.zeros_like(arr)
    h, w = arr.shape[:2]
    out = []
    for (x0, y0, x1, y1), (px, py) in flags:
        side = 1 if x0 > px else -1                  # cloth flies to the right (1) or left (-1) of the pole
        gx0, gy0, gx1, gy1 = max(0, x0 - 1), max(0, y0 - 1), min(w, x1 + 1), min(h, y1 + 1)
        m = np.zeros((h, w), bool)
        m[gy0:gy1, gx0:gx1] = arr[gy0:gy1, gx0:gx1, 3] > 0
        cols = np.arange(w)[None, :]
        m &= (cols > px) if side > 0 else (cols < px)  # the pole stays in the sprite
        layer[m] = arr[m]
        arr[m, 3] = 0
        ys, xs = np.nonzero(m)
        if len(xs) == 0:
            continue
        out.append({'rect': [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1],
                    'pole': [px, py], 'dir': side})
    return Image.fromarray(arr), Image.fromarray(layer), out


def main_part(rgba: np.ndarray) -> np.ndarray:
    """Keeps only the largest connected part (closed by 9 px, like find_sprites)."""
    a = (rgba[..., 3] > 0).astype(np.uint8)
    closed = cv2.morphologyEx(a, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(closed, 8)
    big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    out = rgba.copy()
    out[lab != big, 3] = 0
    return out


def glow_mask(rgba: np.ndarray) -> np.ndarray:
    """Emissive red-orange glow (lava, fire light): saturated warm pixels that are not dark."""
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.int32)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    m = ((h <= 30) | (h >= 172)) & (s >= 150) & (v >= 100)
    return cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)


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
        tone = dict(cfg['tone'])
        arr = np.asarray(spr)
        if tone.pop('glow', False):
            # emissive lava / fire glow (red-orange, saturated, bright): left untouched and kept out
            # of the statistics, so the toned rock does not dim the glow
            tone['mask'] = (arr[..., 3] > 0) & ~glow_mask(arr)
        spr = Image.fromarray(tone_match(arr, **tone))
    smoke = cfg.get('smoke')
    if smoke and 'clear' in smoke:
        # Painted smoke goes: the game draws animated smoke at the chimney instead. (Sources whose
        # smoke overlaps the roof are cleaned beforehand, art/old-levels/desmoke.py, no 'clear'.)
        arr = np.array(spr)
        cx0, cy0, cx1, cy1 = smoke['clear']
        arr[cy0:cy1, cx0:cx1, 3] = 0
        spr = Image.fromarray(arr)
    out = cfg.get('out', kind)
    flags_meta = []
    if FLAGS.get(out):
        spr, layer, flags_meta = cut_flags(spr, FLAGS[out])
        layer.save(f'assets/buildings/{out}_flags.png')
    os.makedirs(os.path.dirname(f'assets/buildings/{out}.png'), exist_ok=True)
    spr.save(f'assets/buildings/{out}.png')

    anchor = np.array([(cfg['anchor'][0] - x0) * s, (cfg['anchor'][1] - y0) * s])
    foot = cfg['foot'] if 'foot' in cfg else (round(cfg['foot_src'][0] * s, 1), round(cfg['foot_src'][1] * s, 1))
    blockers = [{'pos': list(p), 'half': list(hf)} for p, hf in cfg.get('blockers', [])]
    blockers += [{'pos': [round(p[0] * s, 1), round(p[1] * s, 1)], 'half': [round(hf[0] * s, 1), round(hf[1] * s, 1)]}
                 for p, hf in cfg.get('blockers_src', [])]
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
    if smoke:
        # chimney mouths in local world px (relative to the building position = anchor)
        # points: sprite px; points_src: source px
        pts = list(smoke.get('points', [])) + [((qx - x0) * s, (qy - y0) * s) for qx, qy in smoke.get('points_src', [])]
        meta['smoke'] = [[round(px - float(anchor[0]), 1), round(py - float(anchor[1]), 1)] for px, py in pts]
    if flags_meta:
        # rect / pole in sprite px (the flag layer has the sprite's size); dir: cloth side of the pole
        meta['flags'] = flags_meta
        meta['flags_tex'] = f'{out}_flags.png'
    with open(f'assets/buildings/{out}_meta.json', 'w') as f:
        json.dump(meta, f, indent=1)
    print(out, spr.size, 'anchor', meta['anchor'], 'door', meta['door'])


if __name__ == '__main__':
    for k in sys.argv[1:] or KINDS:
        export(k)
