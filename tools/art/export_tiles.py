"""Terrain tiles at the 1 px standard: 1K AI textures (art/terrain/src/tile-<m>.png) -> seamless
256x256 tiles in assets/terrain/tiles/<m>.png; cobble variants are procedural (tools/art/cobble.py).
Order = Terrain.Mat in scripts/terrain.gd.
Also writes assets/terrain/tiles/atlas.png (all materials in one row, order = MATERIALS),
which the terrain shader samples."""
import subprocess, sys
from pathlib import Path
from PIL import Image, ImageEnhance
sys.path.insert(0, 'tools/art')
from pixel_standard import tile_to_world, save_png

MATERIALS = ['grass', 'grass_flowers', 'forest_floor', 'dirt', 'cobble', 'mud', 'water', 'cobble_rim', 'cobble_worn',
             'worn_light', 'worn_heavy']
# Worn grass = grass with clustered packed-dirt pixels (share of dirt), for gradual
# grass -> dirt transitions around buildings (dithered pixel gradient, not blobs).
WORN = {'worn_light': 0.28, 'worn_heavy': 0.62}
PROCEDURAL = {'cobble', 'cobble_rim', 'cobble_worn'}  # tools/art/cobble.py
# Per-material brightness so neighbours sit in one value range (concept: dark dusk).
BRIGHT = {'grass': 1.0, 'grass_flowers': 1.0, 'forest_floor': 0.9, 'dirt': 0.9, 'cobble': 0.95, 'mud': 1.0, 'water': 1.0, 'cobble_rim': 1.0, 'cobble_worn': 0.95, 'worn_light': 1.0, 'worn_heavy': 1.0}
out = Path('assets/terrain/tiles')
grass = tile_to_world(Image.open('art/terrain/src/tile-grass.png'))
save_png(grass, 'art/terrain/src/tile-grass-256.png')
subprocess.run([sys.executable, 'tools/art/cobble.py', 'art/terrain/src', 'art/terrain/src/tile-grass-256.png'], check=True)
def worn(grass: Image.Image, dirt: Image.Image, share: float, seed: int) -> Image.Image:
    import cv2
    import numpy as np
    rng = np.random.default_rng(seed)
    n = rng.random((256, 256)).astype(np.float32)
    # small clusters (1-4 px), wrapping so the tile stays seamless
    big = np.tile(n, (3, 3))
    n = cv2.GaussianBlur(big, (0, 0), 1.1)[256:512, 256:512]
    n = (n - n.min()) / (n.max() - n.min())
    mask = n < np.quantile(n, share)
    g = np.asarray(grass.convert('RGB')).copy()
    d = np.asarray(dirt.convert('RGB'))
    g[mask] = d[mask]
    return Image.fromarray(g)


done = {}
tiles = []
for m in MATERIALS:
    if m in WORN:
        t = worn(done['grass'], done['dirt'], WORN[m], len(tiles))
        save_png(t, out / f'{m}.png')
        tiles.append(t)
        continue
    if m in PROCEDURAL:
        t = Image.open(f'art/terrain/src/tile-{m}-proc.png').convert('RGB')
    else:
        t = tile_to_world(Image.open(f'art/terrain/src/tile-{m}.png'))
    t = ImageEnhance.Brightness(t).enhance(BRIGHT[m])
    save_png(t, out / f'{m}.png')
    done[m] = t
    tiles.append(t)
atlas = Image.new('RGB', (256 * len(tiles), 256))
for i, t in enumerate(tiles):
    atlas.paste(t, (i * 256, 0))
save_png(atlas, out / 'atlas.png')
print('tiles:', ', '.join(MATERIALS))
