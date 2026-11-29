"""Prints the LEVEL_KINDS entries for tools/art/export_buildings.py from art/buildings-c3/measure.json
(anchor/door/foot_src measured by measure.py, then fixed by hand) and the export sizes below.
Hero buildings keep the level-IV lot on every level (like the castle: Kingdom spacing and wear use
the level-1 meta, so the town reserves room for the building to grow); lairs use their own lot."""
import json

SIZES = {   # export width (world px) per level I..IV, or a single size for boss habitats
    'temple': (170, 195, 215, 235), 'wizard_tower': (165, 190, 210, 230),
    'guild_knight': (175, 200, 220, 240), 'guild_berserker': (170, 200, 220, 240),
    'monastery': (170, 200, 220, 240),
    'wyvern_roost': (175, 200, 225, 245), 'sacred_grove': (180, 205, 225, 245),
    'swamp_lair': (170, 200, 225, 245), 'bog_mother_lair': (170, 200, 225, 255),
    'wolf_king_den': 255, 'bandit_lord_hold': 260, 'bone_abbot_abbey': 250, 'dragon_lair': 260,
}
HERO = {'temple', 'wizard_tower', 'guild_knight', 'guild_berserker', 'monastery'}
M = json.load(open('art/buildings-c3/measure.json'))
for k, sz in SIZES.items():
    keys = [(f'{k}_l{i + 1}', w) for i, w in enumerate(sz)] if isinstance(sz, tuple) else [(k, sz)]
    for key, w in keys:
        m = M[key]
        lot = (sz[-1] + 10) if k in HERO else (w + 10)
        print(f"    '{key}': {{'width': {w}, 'anchor': ({m['anchor'][0]}, {m['anchor'][1]}), "
              f"'door': ({m['door'][0]}, {m['door'][1]}), 'foot_src': ({m['foot_src'][0]}, {m['foot_src'][1]}), "
              f"'lot': {lot}, 'main_only': True}},")
