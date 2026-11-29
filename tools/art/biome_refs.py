"""Reference crops from the biome concept boards (art/terrain/ref/<biome>_<part>.png), used as
image references when generating the biome tiles and prop sheets (docs/ART-STANDARD.md, Biomi)."""
from pathlib import Path
from PIL import Image

C = Path('concept')
OUT = Path('art/terrain/ref')
CROPS = {
    'Fearbane Graveyard Terrain Set.png': {
        'gy_scene': (20, 100, 845, 780), 'gy_tiles': (895, 168, 1490, 360), 'gy_props': (878, 588, 1508, 808),
    },
    'Fearbane Mountain Cave Terrain Concept Board.png': {
        'mt_scene': (20, 100, 845, 770), 'mt_tiles': (895, 168, 1490, 362), 'mt_props': (878, 590, 1508, 770),
    },
    'Fearbane Swamp Concept Compendium.png': {
        'sw_scene': (20, 70, 760, 460), 'sw_tiles': (778, 130, 1122, 282), 'sw_props': (1138, 138, 1512, 300),
        'sw_details': (780, 330, 1132, 452),
    },
    'Fearbane Swamp and Bog Mother’s Lair.png': {
        'bog_scene': (10, 70, 780, 490), 'bog_tiles': (800, 310, 1200, 470), 'bog_props': (1230, 300, 1502, 470),
    },
}
for f, crops in CROPS.items():
    im = Image.open(C / f).convert('RGB')
    for name, box in crops.items():
        im.crop(box).save(OUT / f'{name}.png')
        print(name, box)
