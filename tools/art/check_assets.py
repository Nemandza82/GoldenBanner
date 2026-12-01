"""Checks every PNG in assets/ against the 1 px art standard (docs/ART-STANDARD.md).

Per image:
  px    - detected art-pixel block size: an image upscaled by P repeats pixels in PxP blocks
          aligned to a grid, so neighbours inside a block are equal much more often than
          across block borders. 1 px art shows no such grid (px = 1).
  sharp - mean |Laplacian| / contrast; low values mean a smooth (blurred / linear-scaled) image.
  semi  - share of semi-transparent pixels (sprites must have binary alpha).
  size  - checked against the scale table below (world px at zoom 1).
Tiles must be 256x256 and wrap without seams.
Exit code 1 if anything is out of standard. Usage: python tools/art/check_assets.py [-v]"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# (path glob, axis, min, max): visible content size in world px.
SPEC = [
    ('units/warrior/*', 'h', 50, 64), ('units/rogue/*', 'h', 44, 64), ('units/wolf/*', 'h', 24, 50),
    ('units/ranger/*', 'h', 44, 64), ('units/bandit/*', 'h', 44, 60), ('units/skeleton/*', 'h', 46, 62),
    ('units/wraith/*', 'h', 46, 66), ('units/cave_troll/*', 'h', 60, 80), ('units/projectiles/fire_breath*', 'w', 40, 56), ('units/projectiles/*', 'w', 10, 20),
    ('units/worker/*', 'h', 44, 58), ('units/priestess/*', 'h', 50, 64), ('units/mage/*', 'h', 50, 64),
    ('units/dire_wolf/*', 'h', 46, 64), ('units/wild_boar/*', 'h', 36, 54), ('units/ghoul/*', 'h', 40, 56),
    ('units/wolf_king/*', 'h', 70, 96), ('units/wolf_queen/*', 'h', 70, 110), ('units/bandit_lord/*', 'h', 62, 80),
    # content 6
    ('units/knight/*', 'h', 76, 94), ('units/berserker/*', 'h', 54, 68), ('units/monk/*', 'h', 54, 68),
    ('units/bandit_archer/*', 'h', 46, 60), ('units/bog_hag/*', 'h', 44, 60), ('units/forest_spirit/*', 'h', 58, 72),
    ('units/drowner/*', 'h', 42, 58), ('units/wyvern/*', 'h', 60, 136), ('units/giant_leech/*', 'h', 12, 50),
    ('units/toad/*', 'h', 26, 72),
    ('units/bone_abbot/*', 'h', 100, 124), ('units/bog_mother/*', 'h', 96, 124),
    ('units/three_headed_dragon/*', 'h', 120, 210),
    ('buildings/guard_tower_*', 'h', 140, 200),   # towers: tall and narrow
    ('buildings/castle_*', 'w', 200, 300),        # castle I-III grows: 215/250/280
    ('buildings/tavern_*', 'w', 195, 295),        # tavern I-IV grows: 212/240/260/285
    ('buildings/blacksmith_*', 'w', 145, 230),    # blacksmith I-III grows: 155/180/210
    ('buildings/*', 'w', 165, 260),
]
PROP_SPEC = {  # category -> (axis, min, max)
    'conifer': ('h', 70, 150), 'autumn': ('h', 100, 125), 'leafy': ('h', 95, 125), 'dead': ('h', 85, 110),
    'cliff': ('w', 110, 230), 'boulder': ('w', 25, 85), 'ruins': ('w', 140, 200), 'bridge_d': ('w', 180, 230), 'bridge_h': ('w', 180, 230), 'bridge_v': ('h', 160, 210),
    'pillar': ('h', 25, 60),
    # terrain enrichment 2026-11-29 (larger ground props)
    'mossrock': ('w', 14, 60), 'log': ('w', 18, 60), 'cart': ('w', 40, 56), 'fence_up': ('w', 30, 52),
    'fence_down': ('w', 30, 52), 'puddle': ('w', 16, 60), 'sapling': ('h', 40, 56), 'sapling_autumn': ('h', 40, 56),
    'well': ('h', 40, 56),
    # biomes 2026-11-29 (graveyard, mountain, swamp)
    'gravetree': ('h', 70, 110), 'swamptree': ('h', 80, 125), 'crypt': ('w', 70, 95), 'cryptwall': ('w', 45, 70),
    'grave': ('w', 30, 52), 'ironfence_up': ('w', 30, 56), 'ironfence_down': ('w', 30, 56), 'planks': ('w', 30, 60),
    'crag': ('w', 50, 80), 'rockblock': ('w', 20, 64), 'rockslab': ('w', 30, 52), 'rotlog': ('w', 30, 62),
    'stalagmite': ('h', 40, 64),
}
SMALL = ('w', 8, 45)  # every other prop category
MAX_PX, MIN_SHARP, MAX_SEMI = 1.6, 0.18, 0.02


def stats(a: np.ndarray) -> tuple[float, float, float]:
    rgb = a[..., :3].astype(np.float32)
    alpha = a[..., 3] if a.shape[2] == 4 else np.full(a.shape[:2], 255, np.uint8)
    solid = alpha > 0
    both = solid[:, 1:] & solid[:, :-1]
    same = (np.abs(rgb[:, 1:] - rgb[:, :-1]).sum(2) < 6) & both
    px = 1.0
    for p in (2, 3, 4):
        rates = []
        for o in range(p):
            sel_b = both[:, o::p]
            rates.append(same[:, o::p].sum() / max(sel_b.sum(), 1))
        rates = np.array(rates)
        if np.delete(rates, rates.argmin()).mean() - rates.min() > 0.3:
            px = float(p)
            break
    g = rgb.mean(2)
    lap = np.abs(4 * g[1:-1, 1:-1] - g[:-2, 1:-1] - g[2:, 1:-1] - g[1:-1, :-2] - g[1:-1, 2:])
    m = solid[1:-1, 1:-1]
    sharp = float(lap[m].mean() / (g[solid].std() + 1e-3)) if m.any() else 0.0
    semi = float(((alpha > 0) & (alpha < 255)).sum() / max(solid.sum(), 1))
    return px, sharp, semi


def seam(a: np.ndarray) -> float:
    """Edge-wrap difference relative to the image's own neighbour difference (1.0 = seamless)."""
    g = a[..., :3].astype(np.float32)
    inner = np.abs(np.diff(g, axis=1)).mean() + np.abs(np.diff(g, axis=0)).mean()
    wrap = np.abs(g[:, 0] - g[:, -1]).mean() + np.abs(g[0] - g[-1]).mean()
    return float(wrap / max(inner, 1e-3))


def content(a: np.ndarray) -> tuple[int, int]:
    if a.shape[2] < 4:
        return a.shape[1], a.shape[0]
    ys, xs = np.nonzero(a[..., 3] > 0)
    return (int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)) if len(xs) else (0, 0)


def main() -> int:
    verbose = '-v' in sys.argv
    root = Path('assets')
    cats: dict[str, str] = {}
    pj = root / 'terrain/props/props.json'
    if pj.exists():
        for cat, names in json.loads(pj.read_text()).items():
            for n in names:
                cats[n] = cat
    bad = 0
    for f in sorted(root.rglob('*.png')):
        rel = f.relative_to(root).as_posix()
        a = np.asarray(Image.open(f).convert('RGBA'))
        if rel.startswith('map/') or rel.startswith('ui/') or rel.endswith(('atlas.png', '_emit.png', '_emitmap.png', '_flags.png')):
            continue  # nav masks, UI (screen space), the generated atlas and emission layers
        px, sharp, semi = stats(a)
        w, h = content(a)
        issues = []
        if px > MAX_PX:
            issues.append(f'upscaled (px {px:.2f})')
        if sharp < MIN_SHARP:
            issues.append(f'blurry (sharp {sharp:.2f})')
        if rel.startswith('terrain/tiles/'):
            if a.shape[:2] != (256, 256):
                issues.append(f'tile size {a.shape[1]}x{a.shape[0]} != 256')
            s = seam(a)
            if s > 2.5:
                issues.append(f'seam {s:.2f}')
        else:
            if semi > MAX_SEMI:
                issues.append(f'soft alpha {semi:.1%}')
            spec = None
            if rel.startswith('terrain/props/'):
                spec = PROP_SPEC.get(cats.get(f.stem, ''), SMALL)
            else:
                for pat, ax, lo, hi in SPEC:
                    if Path(rel).match(pat):
                        spec = (ax, lo, hi)
                        break
            if spec:
                ax, lo, hi = spec
                v = w if ax == 'w' else h
                # animation frames (attack/death) legitimately go outside the walk size
                if not (lo <= v <= hi) and not ('/units/' in '/' + rel and not f.stem.startswith('walk')):
                    issues.append(f'{ax}={v} outside {lo}-{hi}')
        if issues:
            bad += 1
            print(f'FAIL {rel}: ' + '; '.join(issues))
        elif verbose:
            print(f'ok   {rel}: px {px:.2f} sharp {sharp:.2f} {w}x{h}')
    print('all assets within the standard' if bad == 0 else f'{bad} file(s) out of standard')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
