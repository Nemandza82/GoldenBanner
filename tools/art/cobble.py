"""Procedural cobblestone tiles at the 1 px standard (stones ~10 px), colors from the concept
cobble tile (art/terrain/ref/cobble.png), desaturated blue-grey. Periodic Voronoi -> seamless.
Variants:
  cobble      - town square paving
  cobble_worn - lighter, worn and mossier stones (patches inside the square)
  cobble_rim  - square rim: many stones missing, grass (from the grass tile) between them
Usage: python tools/art/cobble.py <out_dir> [grass_tile.png]  (writes the variants)"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

N, SP = 256, 10.0


def make(seed: int, keep: float = 1.0, grass: np.ndarray | None = None, worn: bool = False) -> Image.Image:
    rng = np.random.default_rng(seed)
    ref = np.asarray(Image.open('art/terrain/ref/cobble.png').convert('RGB')).reshape(-1, 3).astype(np.float32)
    lum = ref.mean(1)
    stone = ref[(lum > np.percentile(lum, 60)) & (lum < np.percentile(lum, 97))]
    stone_mean = stone.mean(0)
    grey = stone_mean.mean()
    stone_mean = stone_mean * 0.35 + np.array([grey * 0.97, grey, grey * 1.07]) * 0.65
    dark = ref[lum < np.percentile(lum, 15)].mean(0)

    g = int(N / SP)
    step = N / g
    pts = np.array([((i + (j % 2) * 0.5 + rng.uniform(-0.3, 0.3)) * step, (j + 0.5 + rng.uniform(-0.3, 0.3)) * step)
                    for j in range(g) for i in range(g)]) % N
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) + 0.5
    d1 = np.full((N, N), 1e9, np.float32); d2 = d1.copy(); idx = np.zeros((N, N), np.int32)
    cx = np.zeros((N, N), np.float32); cy = cx.copy()
    for k, (px, py) in enumerate(pts):
        dx = (xx - px + N / 2) % N - N / 2
        dy = (yy - py + N / 2) % N - N / 2
        d = np.sqrt(dx * dx + (dy * 1.15) ** 2)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        cx = np.where(closer, dx, cx); cy = np.where(closer, dy, cy)
        idx = np.where(closer, k, idx); d1 = np.where(closer, d, d1)

    n = len(pts)
    tone = rng.normal(0, 0.07, n)
    tone[rng.random(n) < 0.08] -= 0.22                     # a few dark stones
    if worn:
        tone += 0.12                                       # worn = lighter, smoother
    tint = rng.normal(0, 5, (n, 1)) + np.array([[-2.0, 0.0, 3.0]])
    edge = d2 - d1
    r = np.maximum(d1 + edge * 0.5, 1)
    shade = -(cx + cy) / (r * 1.4)                         # light from the upper left
    level = np.clip(np.round((shade * 0.5 + 0.5) * 3) / 3, 0, 1)
    k = 0.92 + tone[idx] + (level - 0.5) * (0.25 if worn else 0.4)
    img = stone_mean[None, None, :] * k[..., None] + tint[idx]
    noise = rng.random((N, N))
    img += ((noise < 0.06)[..., None]) * -14
    gap = edge < 1.7
    moss = np.array([46, 54, 34], np.float32)
    img[gap] = dark * 0.85
    img[gap & (noise < (0.6 if worn else 0.35))] = moss
    img[(edge >= 1.7) & (edge < 2.6) & (cx + cy > 0)] *= 0.82
    if worn:
        mossy = rng.random(n) < 0.18                       # moss creeping over some stones
        img[mossy[idx] & (noise < 0.45) & ~gap] = moss * 1.1
    if grass is not None:
        gone = rng.random(n) > keep                        # missing stones show the grass
        img[gap | gone[idx]] = grass[gap | gone[idx]]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    make(7).save(out / 'tile-cobble-proc.png')
    make(8, worn=True).save(out / 'tile-cobble_worn-proc.png')
    if len(sys.argv) > 2:
        grass = np.asarray(Image.open(sys.argv[2]).convert('RGB')).astype(np.float32)
        make(9, keep=0.45, grass=grass).save(out / 'tile-cobble_rim-proc.png')
    print('cobble tiles ->', out)
