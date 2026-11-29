"""Erases AI leftovers (a stray red roof copied from the guild ref) from picked sources by painting
polygons pure green, then writes art/env/src/<key>-v3.png. Polygons in 800 px preview coords."""
from PIL import Image, ImageDraw
S = 2048 / 800
FIX = {
    ('wizard_tower_l2', 'a'): [[(0, 80), (348, 80), (348, 293), (292, 298), (232, 318), (178, 335), (172, 445), (0, 445)]],
    ('temple_l3', 'b'): [[(500, 70), (730, 70), (730, 292), (562, 292), (532, 200), (502, 130)],
                         [(215, 85), (275, 85), (275, 170), (215, 170)]],
}
for (k, sfx), polys in FIX.items():
    im = Image.open(f'art/buildings-c3/src/{k}-{sfx}.png').convert('RGB')
    d = ImageDraw.Draw(im)
    for poly in polys:
        d.polygon([(x * S, y * S) for x, y in poly], fill=(0, 255, 0))
    im.save(f'art/env/src/{k}-v3.png')
    im.resize((800, 800)).save(f'art/buildings-c3/out/clean_{k}.png')
