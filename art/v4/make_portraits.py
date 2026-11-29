"""Selection-panel portraits (96x104) cropped from the concept sheets, BOX downscale.
Cave creeps are tone-matched toward the game palette. Usage: python art/v4/make_portraits.py"""
import sys
import numpy as np
from PIL import Image
sys.path.append('tools/art')
from tone_match import tone_match
W, H = 96, 104
C = 'concept/Fearbane '
JOBS = {  # kind: (sheet, x0, y0, width) -> height follows the 96x104 aspect
    'rogue': (C + 'Hero Units Rogue.png', 190, 150, 400, 0),
    'ranger': (C + 'Hero Units Concept Sheet.png', 428, 150, 270, 0),
    'bandit': (C + 'Mountain Cave Creeps.png', 358, 556, 108, 0.7),
    'cave_troll': (C + 'Mountain Cave Creeps.png', 205, 238, 190, 0.7),
    'skeleton': (C + 'Graveyard Creature Compendium.png', 140, 238, 190, 0),
    'wraith': (C + 'Graveyard Creature Compendium.png', 205, 735, 215, 0),
    'worker': (C + 'Town NPC Concept Art.png', 40, 245, 180, 0),
    'priestess': (C + 'Hero Units Concept Sheet.png', 1195, 150, 270, 0),
    'mage': (C + 'Hero Units II.png', 40, 150, 270, 0),
    'dire_wolf': (C + 'Forest Creature Concept.png', 500, 132, 220, 0),
    'wild_boar': (C + 'Forest Creature Concept.png', 895, 135, 220, 0),
    'ghoul': (C + 'Graveyard Creature Compendium.png', 200, 494, 180, 0),
    'wolf_king': (C + 'Boss Concept Art.png', 250, 492, 190, 0),
    'bandit_lord': (C + 'Boss Concept Art.png', 170, 770, 195, 0),
    # content 6 (art/v6)
    'knight': (C + 'Hero Units Concept Sheet.png', 820, 140, 260, 0),
    'berserker': (C + 'Hero Units II.png', 820, 150, 260, 0),
    'monk': (C + 'Hero Units II.png', 1180, 145, 250, 0),
    'bandit_archer': (C + 'Mountain Cave Creeps.png', 272, 500, 115, 0.7),
    'forest_spirit': (C + 'Forest Creature Concept.png', 1290, 80, 210, 0),
    'wyvern': (C + 'Mountain Cave Creeps.png', 300, 790, 165, 0.5),
    'drowner': (C + 'Swamp Creep Concept Art.png', 272, 228, 165, 0),
    'bog_hag': (C + 'Swamp Creep Concept Art.png', 225, 478, 175, 0),
    'giant_leech': (C + 'Swamp Creep Concept Art.png', 190, 770, 195, 0),
    'toad': (C + 'Swamp Creep Concept Art.png', 860, 745, 220, 0),
    'bone_abbot': (C + 'Creeps - Bone Abbot and Bog Mother.png', 120, 90, 200, 0),
    'bog_mother': (C + 'Creeps - Bone Abbot and Bog Mother.png', 90, 560, 230, 0),
    'three_headed_dragon': (C + 'Boss Concept Art.png', 175, 196, 220, 0),
}
only = sys.argv[1:]
for k, (sheet, x, y, w, tm) in JOBS.items():
    if only and k not in only:
        continue
    h = round(w * H / W)
    im = Image.open(sheet).convert('RGB').crop((x, y, x + w, y + h)).resize((W, H), Image.BOX).convert('RGBA')
    if tm:
        im = Image.fromarray(tone_match(np.asarray(im), strength=tm))
    im.save(f'assets/ui/portrait_{k}.png')
    print(k, (x, y, w, h))
