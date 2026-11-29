"""Crops the concept stages (I-IV), the boss habitats and the UI icons used as image-model refs
(content batch 3: hero buildings, wyvern/grove/swamp lairs, boss habitats)."""
from PIL import Image, ImageDraw
S3 = 'concept/Fearbane Buildings Concept Sheet 3.png'
S4 = 'concept/Fearbane Buildings Concept Sheet 4.png'
HB = 'concept/Fearbane Habitats Concept Sheet.png'
SW = 'concept/Fearbane Swamp Concept Compendium.png'
BM = 'concept/Fearbane Swamp and Bog Mother’s Lair.png'
BB = 'concept/Fearbane Habitats Concept Boss Board.png'
CROPS = {
    'temple_l1': (S3, (262, 95, 492, 278)), 'temple_l2': (S3, (555, 88, 792, 278)),
    'temple_l3': (S3, (850, 40, 1130, 278)), 'temple_l4': (S3, (1195, 38, 1515, 278)),
    'wizard_tower_l1': (S3, (272, 410, 482, 592)), 'wizard_tower_l2': (S3, (555, 362, 802, 592)),
    'wizard_tower_l3': (S3, (860, 338, 1132, 592)), 'wizard_tower_l4': (S3, (1195, 328, 1512, 592)),
    'guild_knight_l1': (S3, (280, 712, 505, 918)), 'guild_knight_l2': (S3, (540, 700, 802, 918)),
    'guild_knight_l3': (S3, (850, 672, 1142, 918)), 'guild_knight_l4': (S3, (1180, 645, 1515, 918)),
    'guild_berserker_l1': (S4, (264, 140, 525, 398)), 'guild_berserker_l2': (S4, (548, 150, 832, 412)),
    'guild_berserker_l3': (S4, (845, 120, 1137, 422)), 'guild_berserker_l4': (S4, (1168, 112, 1512, 422)),
    'monastery_l1': (S4, (215, 640, 502, 878)), 'monastery_l2': (S4, (515, 588, 802, 882)),
    'monastery_l3': (S4, (830, 562, 1132, 882)), 'monastery_l4': (S4, (1165, 528, 1515, 882)),
    'wyvern_roost_l1': (HB, (250, 140, 512, 432)), 'wyvern_roost_l2': (HB, (538, 108, 827, 432)),
    'wyvern_roost_l3': (HB, (850, 92, 1142, 432)), 'wyvern_roost_l4': (HB, (1168, 62, 1515, 432)),
    'sacred_grove_l1': (HB, (266, 588, 507, 868)), 'sacred_grove_l2': (HB, (528, 542, 827, 872)),
    'sacred_grove_l3': (HB, (835, 538, 1142, 872)), 'sacred_grove_l4': (HB, (1165, 522, 1512, 872)),
    'swamp_lair_l1': (SW, (28, 638, 342, 872)), 'swamp_lair_l2': (SW, (368, 608, 682, 872)),
    'swamp_lair_l3': (SW, (703, 588, 1047, 882)), 'swamp_lair_l4': (SW, (1073, 502, 1527, 892)),
    'bog_mother_lair_l1': (BM, (22, 628, 332, 852)), 'bog_mother_lair_l2': (BM, (348, 588, 676, 862)),
    'bog_mother_lair_l3': (BM, (700, 588, 1052, 862)), 'bog_mother_lair_l4': (BM, (1084, 510, 1518, 862)),
    'wolf_king_den': (BB, (128, 102, 568, 472)), 'bandit_lord_hold': (BB, (898, 108, 1352, 472)),
    'bone_abbot_abbey': (BB, (88, 528, 584, 942)), 'dragon_lair': (BB, (828, 538, 1334, 984)),
    'icon_temple': (S3, (26, 104, 104, 190)), 'icon_wizard_tower': (S3, (24, 372, 106, 452)),
    'icon_guild_knight': (S3, (28, 688, 106, 762)), 'icon_guild_berserker': (S4, (18, 140, 106, 216)),
    'icon_monastery': (S4, (24, 560, 106, 642)), 'icon_wyvern_roost': (HB, (20, 130, 106, 216)),
    'icon_sacred_grove': (HB, (20, 570, 102, 666)), 'icon_swamp_lair': (SW, (574, 522, 642, 571)),
    'icon_bog_mother_lair': (BM, (308, 518, 388, 580)), 'icon_wolf_king_den': (BB, (22, 122, 92, 196)),
    'icon_bandit_lord_hold': (BB, (786, 126, 862, 192)), 'icon_bone_abbot_abbey': (BB, (22, 532, 88, 612)),
    'icon_dragon_lair': (BB, (782, 538, 864, 616)),
}
# Text blocks next to the boss habitats (sheet px), painted over with the backdrop colour.
MASK = {
    BB: [(88, 100, 186, 335), (88, 100, 248, 202), (898, 108, 1040, 200), (898, 200, 957, 352), (88, 528, 268, 606),
         (88, 606, 166, 818), (828, 538, 1066, 626), (828, 626, 964, 838)],
}


def load(f):
    im = Image.open(f).convert('RGB')
    d = ImageDraw.Draw(im)
    for box in MASK.get(f, []):
        d.rectangle(box, fill=(19, 17, 15))
    return im


if __name__ == '__main__':
    ims = []
    for k, (f, box) in CROPS.items():
        im = load(f).crop(box)
        im.save(f'art/buildings-c3/refs/{k}.png')
        ims.append((k, im))
    W = 1800; x = y = 0; rowh = 0; pos = []
    for k, im in ims:
        if x + im.width > W:
            x = 0; y += rowh + 20; rowh = 0
        pos.append((k, im, x, y)); x += im.width + 8; rowh = max(rowh, im.height)
    sheet = Image.new('RGB', (W, y + rowh + 20), (60, 0, 60)); d = ImageDraw.Draw(sheet)
    for k, im, x, y in pos:
        sheet.paste(im, (x, y + 16)); d.text((x, y), k, fill=(255, 255, 255))
    sheet.save('art/buildings-c3/out/crops.png')
