"""Crops the concept views (level I-III, main view, UI icon) used as image-model refs."""
from PIL import Image, ImageDraw
C2 = 'concept/Fearbane Buildings Concept Sheet 2.png'
GY = 'concept/Fearbane Graveyard Building Concept.png'
CV = 'concept/Fearbane Mountain Cave Building Concept.png'
CROPS = {
    'guard_tower_l1': (C2, (495, 155, 680, 322)), 'guard_tower_l2': (C2, (695, 135, 880, 322)),
    'guard_tower_l3': (C2, (895, 135, 1095, 322)), 'guard_tower_main': (C2, (12, 88, 445, 365)),
    'marketplace_l1': (C2, (495, 480, 670, 622)), 'marketplace_l2': (C2, (680, 470, 885, 622)),
    'marketplace_l3': (C2, (895, 448, 1100, 622)), 'marketplace_main': (C2, (12, 372, 458, 665)),
    'guild_ranger_l1': (C2, (488, 790, 672, 942)), 'guild_ranger_l2': (C2, (672, 780, 872, 942)),
    'guild_ranger_l3': (C2, (885, 752, 1098, 942)), 'guild_ranger_main': (C2, (12, 676, 452, 995)),
    'graveyard_l1': (GY, (772, 212, 978, 372)), 'graveyard_l2': (GY, (1012, 178, 1220, 372)),
    'graveyard_l3': (GY, (1252, 132, 1512, 372)), 'graveyard_main': (GY, (12, 48, 760, 692)),
    'cave_l1': (CV, (772, 208, 978, 372)), 'cave_l2': (CV, (1002, 178, 1210, 372)),
    'cave_l3': (CV, (1252, 128, 1512, 372)), 'cave_main': (CV, (18, 92, 762, 692)),
    'icon_guard_tower': (C2, (476, 76, 530, 132)), 'icon_marketplace': (C2, (480, 390, 538, 448)),
    'icon_guild_ranger': (C2, (476, 690, 538, 750)), 'icon_graveyard': (GY, (372, 789, 501, 917)),
    'icon_cave': (CV, (372, 789, 501, 917)),
}
if __name__ == '__main__':
    ims = []
    for k, (f, box) in CROPS.items():
        im = Image.open(f).convert('RGB').crop(box)
        im.save(f'art/buildings-new/refs/{k}.png')
        ims.append((k, im))
    W = 1600; x = y = 0; rowh = 0; pos = []
    for k, im in ims:
        if x + im.width > W:
            x = 0; y += rowh + 20; rowh = 0
        pos.append((k, im, x, y)); x += im.width + 8; rowh = max(rowh, im.height)
    sheet = Image.new('RGB', (W, y + rowh + 20), (60, 0, 60)); d = ImageDraw.Draw(sheet)
    for k, im, x, y in pos:
        sheet.paste(im, (x, y + 16)); d.text((x, y), k, fill=(255, 255, 255))
    sheet.save('art/buildings-new/out/crops.png')
