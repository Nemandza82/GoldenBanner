"""Concept crops used as references for the v6 units (art/v6/refs/<name>.png).
Usage: python art/v6/crops.py"""
from PIL import Image
C = 'concept/Fearbane '
H1, H2 = C + 'Hero Units Concept Sheet.png', C + 'Hero Units II.png'
CAVE, FOREST, SWAMP = C + 'Mountain Cave Creeps.png', C + 'Forest Creature Concept.png', C + 'Swamp Creep Concept Art.png'
BB, BOSS = C + 'Creeps - Bone Abbot and Bog Mother.png', C + 'Boss Concept Art.png'
CROPS = {
    'knight-face': (H1, 772, 140, 1138, 440), 'knight-anim': (H1, 772, 595, 1138, 805), 'knight-turn': (H1, 772, 810, 1138, 910),
    'berserker-face': (H2, 772, 140, 1138, 440), 'berserker-anim': (H2, 772, 595, 1138, 800), 'berserker-turn': (H2, 772, 810, 1138, 940),
    'monk-face': (H2, 1150, 140, 1520, 440), 'monk-anim': (H2, 1150, 595, 1520, 800), 'monk-turn': (H2, 1150, 810, 1520, 940),
    'bandit_archer-face': (CAVE, 20, 480, 480, 690), 'bandit_archer-anim': (CAVE, 505, 580, 965, 670),
    'forest_spirit-face': (FOREST, 1160, 10, 1530, 370), 'forest_spirit-anim': (FOREST, 1160, 520, 1530, 925),
    'wyvern-face': (CAVE, 20, 735, 505, 975), 'wyvern-anim': (CAVE, 510, 730, 1265, 950),
    'drowner-face': (SWAMP, 20, 225, 510, 432), 'drowner-anim': (SWAMP, 520, 250, 1260, 370),
    'bog_hag-face': (SWAMP, 20, 475, 510, 688), 'bog_hag-anim': (SWAMP, 520, 500, 1260, 630),
    'giant_leech-face': (SWAMP, 20, 740, 440, 970), 'giant_leech-anim': (SWAMP, 375, 745, 760, 945),
    'toad-face': (SWAMP, 780, 740, 1120, 970), 'toad-anim': (SWAMP, 1130, 745, 1510, 920),
    'bone_abbot-face': (BB, 15, 60, 400, 470), 'bone_abbot-turn': (BB, 405, 140, 1060, 425), 'bone_abbot-detail': (BB, 1090, 140, 1360, 390),
    'bog_mother-face': (BB, 15, 505, 400, 975), 'bog_mother-turn': (BB, 400, 640, 1095, 905), 'bog_mother-detail': (BB, 1095, 615, 1365, 840),
    'dragon-face': (BOSS, 20, 195, 468, 432), 'dragon-anim': (BOSS, 470, 210, 1285, 380),
}
for k, (f, *box) in CROPS.items():
    Image.open(f).convert('RGB').crop(box).save(f'art/v6/refs/{k}.png')
print(len(CROPS), 'crops')
