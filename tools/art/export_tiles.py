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
             'worn_light', 'worn_heavy', 'moss', 'grass_dry', 'rut',
             # biomes (docs/ART-STANDARD.md "Biomi")
             'dead_grass', 'grave_soil', 'rock_ground', 'gravel', 'bog', 'shallows', 'bog_water']
# Worn grass = grass with clustered packed-dirt pixels (share of dirt), for gradual
# grass -> dirt transitions around buildings (dithered pixel gradient, not blobs).
WORN = {'worn_light': 0.28, 'worn_heavy': 0.62}
PROCEDURAL = {'cobble', 'cobble_rim', 'cobble_worn'}  # tools/art/cobble.py
# Per-material brightness so neighbours sit in one value range (concept: dark dusk).
BRIGHT = {'grass': 1.0, 'grass_flowers': 1.0, 'forest_floor': 0.9, 'dirt': 0.9, 'cobble': 0.95, 'mud': 1.0, 'water': 1.0, 'cobble_rim': 1.0, 'cobble_worn': 0.95, 'worn_light': 1.0, 'worn_heavy': 1.0, 'moss': 1.12, 'grass_dry': 1.0, 'rut': 1.0,
          'dead_grass': 0.92, 'grave_soil': 1.2, 'rock_ground': 0.92, 'gravel': 1.0, 'bog': 1.0, 'shallows': 1.0, 'bog_water': 1.0}
# Per-material RGB multipliers after the brightness (grass_dry: the AI tile came out almost
# like grass, so it is warmed toward straw here).
TINT = {'grass_dry': (1.13, 1.04, 0.78), 'dead_grass': (1.06, 0.95, 0.8), 'rock_ground': (0.97, 1.0, 1.06), 'shallows': (0.86, 0.95, 0.95)}
# Biome tiles: tone match toward the game's terrain look (concepts: purple haze, light stone),
# kwargs for tools/art/tone_match.py; DESAT = share of colour removed before the tint.
TONE = {'rock_ground': dict(strength=0.75, ref='terrain', sat=0.55), 'gravel': dict(strength=0.4, ref='terrain'),
        'bog': dict(strength=0.35, ref='terrain'), 'bog_water': dict(strength=0.3, ref='terrain', lum=0.0)}
DESAT = {'dead_grass': 0.62}
# Big-feature tiles (slabs) ghost with the soft seam blend of tile_to_world: these are made
# seamless with a hard, clustered cut between the image and its half-rolled copy instead.
CUT = {'rock_ground', 'gravel'}


def tileable_cut(img: Image.Image, border: float = 0.3, seed: int = 3) -> Image.Image:
    import cv2
    import numpy as np
    a = np.asarray(img.convert('RGB'))
    h, w = a.shape[:2]
    rolled = np.roll(a, (h // 2, w // 2), (0, 1))
    def ramp(n: int) -> np.ndarray:
        return np.clip(np.minimum(np.arange(n), np.arange(n)[::-1]) / (n * border), 0, 1)
    wgt = np.minimum.outer(ramp(h), ramp(w))
    n = np.random.default_rng(seed).random((h, w)).astype(np.float32)
    n = cv2.GaussianBlur(np.tile(n, (3, 3)), (0, 0), 3.0)[h:2 * h, w:2 * w]
    n = (n - n.min()) / (n.max() - n.min())
    keep = wgt > n
    return Image.fromarray(np.where(keep[..., None], a, rolled))
out = Path('assets/terrain/tiles')
grass = tile_to_world(Image.open('art/terrain/src/tile-grass.png'))
save_png(grass, 'art/terrain/src/tile-grass-256.png')
subprocess.run([sys.executable, 'tools/art/cobble.py', 'art/terrain/src', 'art/terrain/src/tile-grass-256.png'], check=True)
def rut(dirt: Image.Image) -> Image.Image:
    """Wheel-rut ground: the dirt tile darkened, with small dark clustered dents (seamless)."""
    import cv2
    import numpy as np
    rng = np.random.default_rng(7)
    d = np.asarray(dirt.convert('RGB')).astype(np.float32) * 0.72
    n = np.tile(rng.random((256, 256)).astype(np.float32), (3, 3))
    n = cv2.GaussianBlur(n, (0, 0), 1.2)[256:512, 256:512]
    d[n < np.quantile(n, 0.18)] *= 0.75
    return Image.fromarray(np.clip(d, 0, 255).astype(np.uint8))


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
    if m == 'rut':
        t = rut(done['dirt'])
        save_png(t, out / f'{m}.png')
        tiles.append(t)
        continue
    if m in PROCEDURAL:
        t = Image.open(f'art/terrain/src/tile-{m}-proc.png').convert('RGB')
    elif m in CUT:
        t = tileable_cut(Image.open(f'art/terrain/src/tile-{m}.png').convert('RGB').resize((256, 256), Image.BOX))
    else:
        t = tile_to_world(Image.open(f'art/terrain/src/tile-{m}.png'))
    if m in TONE:
        import numpy as np
        from tone_match import tone_match
        a = np.dstack([np.asarray(t.convert('RGB')), np.full((256, 256), 255, np.uint8)])
        t = Image.fromarray(tone_match(a, **TONE[m])[..., :3])
    if m in DESAT:
        import numpy as np
        a = np.asarray(t, np.float32)
        g = a.mean(axis=2, keepdims=True)
        t = Image.fromarray(np.clip(a + (g - a) * DESAT[m], 0, 255).astype(np.uint8))
    t = ImageEnhance.Brightness(t).enhance(BRIGHT[m])
    if m in TINT:
        import numpy as np
        t = Image.fromarray(np.clip(np.asarray(t, np.float32) * np.array(TINT[m]), 0, 255).astype(np.uint8))
    save_png(t, out / f'{m}.png')
    done[m] = t
    tiles.append(t)
atlas = Image.new('RGB', (256 * len(tiles), 256))
for i, t in enumerate(tiles):
    atlas.paste(t, (i * 256, 0))
save_png(atlas, out / 'atlas.png')
print('tiles:', ', '.join(MATERIALS))
