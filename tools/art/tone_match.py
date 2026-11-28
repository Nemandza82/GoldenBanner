"""Tone match: pulls a generated asset's luminance, saturation and color cast toward the reference
look of the game (docs/ART-STANDARD.md, "Paleta i boje", "Tone match").

Works in CIE Lab on the opaque pixels only (alpha and pixel layout are never changed, so the art
stays pixel-crisp; there is no blur, every pixel is mapped on its own):
  L      mean/std matching to the reference lightness (dark dusk palette),
  a, b   the mean color cast (e.g. a purple haze, a too-green moss) is shifted toward the
         reference mean, weighted per pixel by its chroma so greys stay grey,
  chroma scaled so the mean chroma matches the reference (desaturates bright moss / skies).
The result is blended with the original by `strength` (0 = untouched, 1 = full match).
Painted lights (warm, saturated, bright pixels: flames, lit windows) are protected by default so
export_lights.py still finds them and torches do not go dull.

References (`--ref`, default "game"):
  game       in-game buildings (assets/buildings/<kind>.png, alpha pixels) + the world terrain
             concept (concept/Fearbane World Terrain Concept Sheet.png, non-background pixels)
             + the main buildings concept (concept/Fearbane Buildings Concept.png)
  buildings  in-game buildings only
  terrain    the world terrain concept only
  <file.png> any image(s): alpha pixels, or non-black pixels if it has no alpha
Reference statistics are cached in tools/art/tone_ref.json (delete it after changing the refs).

CLI:
  python tools/art/tone_match.py <in.png> <out.png> [--strength 0.8] [--ref game]
         [--lum 1.0] [--chroma 1.0] [--cast 1.0] [--sat 1.0] [--no-protect] [--green]
  python tools/art/tone_match.py --stats <img.png> [...]      print the Lab stats vs the reference
  --green: the input is on a #00FF00 green screen (AI source); keyed pixels are left untouched.
Python:
  from tone_match import tone_match          (tools/art on sys.path)
  rgba_out = tone_match(rgba_uint8, strength=0.8)
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(__file__).with_name('tone_ref.json')
BUILDINGS = ['castle', 'guild_warrior', 'blacksmith', 'lair', 'tavern']
REFS = {
    'buildings': [f'assets/buildings/{k}.png' for k in BUILDINGS],
    'terrain': ['concept/Fearbane World Terrain Concept Sheet.png'],
    'game': [f'assets/buildings/{k}.png' for k in BUILDINGS]
            + ['concept/Fearbane World Terrain Concept Sheet.png', 'concept/Fearbane Buildings Concept.png'],
}
# Concept sheets have a near-black backdrop and frames: only pixels brighter than this (Lab L)
# count as content.
CONCEPT_MIN_L = 9.0


def to_lab(rgb: np.ndarray) -> np.ndarray:
    return cv2.cvtColor(rgb.astype(np.float32) / 255.0, cv2.COLOR_RGB2Lab)


def from_lab(lab: np.ndarray) -> np.ndarray:
    rgb = cv2.cvtColor(lab.astype(np.float32), cv2.COLOR_Lab2RGB)
    return (np.clip(rgb, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)


def lab_pixels(path: str | Path) -> np.ndarray:
    """N x 3 Lab samples of an image's content (alpha > 0, or non-black for opaque sheets)."""
    im = Image.open(ROOT / path if not Path(path).is_absolute() else path).convert('RGBA')
    if im.width * im.height > 1_200_000:
        im = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
    a = np.asarray(im)
    lab = to_lab(a[..., :3])
    mask = a[..., 3] > 0
    if mask.all():
        mask = lab[..., 0] > CONCEPT_MIN_L
    return lab[mask]


def stats_of(lab: np.ndarray) -> dict:
    C = np.hypot(lab[:, 1], lab[:, 2])
    return {'L_mean': float(lab[:, 0].mean()), 'L_std': float(lab[:, 0].std()),
            'a_mean': float(lab[:, 1].mean()), 'b_mean': float(lab[:, 2].mean()),
            'C_mean': float(C.mean()), 'C_std': float(C.std()), 'n': int(len(lab))}


def ref_stats(ref: str = 'game') -> dict:
    cache = json.loads(CACHE.read_text()) if CACHE.exists() else {}
    if ref in cache:
        return cache[ref]
    files = REFS.get(ref, ref.split(','))
    # every file weighs the same, whatever its pixel count
    parts = [lab_pixels(f) for f in files]
    n = min(len(p) for p in parts)
    rng = np.random.default_rng(0)
    lab = np.concatenate([p[rng.choice(len(p), n, replace=False)] for p in parts])
    st = stats_of(lab)
    cache[ref] = st
    CACHE.write_text(json.dumps(cache, indent=1))
    return st


def light_mask(rgb: np.ndarray) -> np.ndarray:
    """Painted lights (same test as export_lights.light_core, a bit wider)."""
    hsv = cv2.cvtColor(np.ascontiguousarray(rgb), cv2.COLOR_RGB2HSV).astype(np.int32)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    warm = (h >= 4) & (h <= 34) & (s >= 190) & (v >= 140)
    hot = (h >= 8) & (h <= 40) & (v >= 215) & (s >= 60)
    return warm | hot


def green_mask(rgb: np.ndarray) -> np.ndarray:
    r, g, b = [rgb[..., i].astype(np.int32) for i in range(3)]
    return (g > 70) & (g > r * 1.3 + 10) & (g > b * 1.3 + 10)


def tone_match(rgba: np.ndarray, strength: float = 0.8, ref: str = 'game', lum: float = 1.0,
               chroma: float = 1.0, cast: float = 1.0, protect: bool = True,
               mask: np.ndarray | None = None, sat: float = 1.0) -> np.ndarray:
    """Returns a copy of `rgba` (H x W x 4 uint8, or x3) toned toward the reference.
    lum/chroma/cast scale the three corrections separately (0..1); `sat` is an extra chroma factor
    after the match (e.g. 0.7 mutes a too-bright moss); `mask` limits the pixels used
    and changed (default: alpha > 0; for a fully opaque image: the pixels brighter than the
    near-black concept backdrop)."""
    rgba = np.ascontiguousarray(rgba)
    rgb = rgba[..., :3]
    lab = to_lab(rgb)
    if mask is not None:
        sel = mask
    elif rgba.shape[-1] == 4 and not (rgba[..., 3] > 0).all():
        sel = rgba[..., 3] > 0
    else:
        sel = lab[..., 0] > CONCEPT_MIN_L
    if not sel.any():
        return rgba.copy()
    R = ref_stats(ref)
    px = lab[sel]
    S = stats_of(px)
    out = px.copy()
    # L: mean/std transfer
    sd = R['L_std'] / max(S['L_std'], 1e-3)
    L2 = (px[:, 0] - S['L_mean']) * sd + R['L_mean']
    out[:, 0] = px[:, 0] + (L2 - px[:, 0]) * lum
    # color cast: shift a/b mean toward the reference, weighted by each pixel's chroma
    C = np.hypot(px[:, 1], px[:, 2])
    wC = np.clip(C / max(S['C_mean'], 1e-3), 0.0, 1.5)
    da, db = R['a_mean'] - S['a_mean'], R['b_mean'] - S['b_mean']
    out[:, 1] += da * wC * cast
    out[:, 2] += db * wC * cast
    # chroma: mean ratio (zero stays zero, greys stay grey)
    C2 = np.hypot(out[:, 1], out[:, 2])
    k = R['C_mean'] / max(float(C2.mean()), 1e-3)
    k = 1.0 + (k - 1.0) * chroma
    out[:, 1:] *= k * sat
    res = px + (out - px) * strength
    lab2 = lab.copy()
    lab2[sel] = res
    new = from_lab(lab2)
    keep = ~sel
    if protect:
        keep |= light_mask(rgb)
    new[keep] = rgb[keep]
    out_rgba = rgba.copy()
    out_rgba[..., :3] = new
    return out_rgba


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('inp', nargs='?')
    ap.add_argument('out', nargs='?')
    ap.add_argument('--strength', type=float, default=0.8)
    ap.add_argument('--ref', default='game')
    ap.add_argument('--lum', type=float, default=1.0)
    ap.add_argument('--chroma', type=float, default=1.0)
    ap.add_argument('--cast', type=float, default=1.0)
    ap.add_argument('--sat', type=float, default=1.0, help='extra chroma factor after the match')
    ap.add_argument('--no-protect', action='store_true')
    ap.add_argument('--green', action='store_true', help='input is on a #00FF00 green screen')
    ap.add_argument('--stats', nargs='+', metavar='IMG')
    a = ap.parse_args()
    R = ref_stats(a.ref)
    if a.stats:
        print('ref', a.ref, {k: round(v, 1) for k, v in R.items()})
        for f in a.stats:
            print(f, {k: round(v, 1) for k, v in stats_of(lab_pixels(f)).items()})
        return
    if not a.inp or not a.out:
        ap.error('in and out are required (or --stats)')
    im = np.asarray(Image.open(a.inp).convert('RGBA'))
    mask = ~green_mask(im[..., :3]) if a.green else None
    if a.green:
        mask &= im[..., 3] > 0
    elif (im[..., 3] > 0).all():
        # opaque concept crop: the near-black backdrop is not content
        mask = to_lab(im[..., :3])[..., 0] > CONCEPT_MIN_L
    res = tone_match(im, a.strength, a.ref, a.lum, a.chroma, a.cast, not a.no_protect, mask, a.sat)
    Image.fromarray(res).save(a.out)
    before = stats_of(to_lab(im[..., :3])[(im[..., 3] > 0) if mask is None else mask])
    after = stats_of(to_lab(res[..., :3])[(res[..., 3] > 0) if mask is None else mask])
    print('ref   ', {k: round(v, 1) for k, v in R.items() if k != 'n'})
    print('before', {k: round(v, 1) for k, v in before.items() if k != 'n'})
    print('after ', {k: round(v, 1) for k, v in after.items() if k != 'n'})


if __name__ == '__main__':
    main()
