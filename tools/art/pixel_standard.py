"""The 1 px art standard (docs/ART-STANDARD.md): helpers every asset export goes through.

Rule: 1 art pixel = 1 world pixel at camera zoom 1. AI images are drawn much larger, so every
sprite/tile is reduced to its target WORLD size here (BOX filter = average of the source block,
keeps the pixel-art look), alpha is made binary, and tiles are made seamless.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from slice_sheet import key_green, find_sprites  # noqa: E402,F401  (re-exported)

ALPHA_CUT = 110


def premul_resize(rgba: np.ndarray, size: tuple[int, int]) -> np.ndarray:
    """BOX-resize an RGBA array without dark/green fringes (premultiplied alpha)."""
    a = rgba[..., 3:4].astype(np.float32) / 255.0
    rgb = rgba[..., :3].astype(np.float32) * a
    rgb_s = np.asarray(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).resize(size, Image.BOX), np.float32)
    a_s = np.asarray(Image.fromarray((a[..., 0] * 255).astype(np.uint8)).resize(size, Image.BOX), np.float32) / 255.0
    out = np.zeros((size[1], size[0], 4), np.uint8)
    safe = np.maximum(a_s, 1e-3)[..., None]
    out[..., :3] = np.clip(rgb_s / safe, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(a_s * 255 >= ALPHA_CUT, 255, 0).astype(np.uint8)
    return out


def to_world(rgba: np.ndarray, width: int | None = None, height: int | None = None) -> Image.Image:
    """Crops to content and reduces a keyed sprite to its world size (give width OR height)."""
    ys, xs = np.nonzero(rgba[..., 3] > 0)
    rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = rgba.shape[:2]
    if width is not None:
        size = (width, max(1, round(h * width / w)))
    else:
        size = (max(1, round(w * height / h)), height)
    out = premul_resize(rgba, size)
    ys, xs = np.nonzero(out[..., 3] > 0)
    return Image.fromarray(out[ys.min():ys.max() + 1, xs.min():xs.max() + 1])


def tile_to_world(img: Image.Image, size: int = 256) -> Image.Image:
    """Reduces a 1K AI texture to a size x size tile and makes it seamless."""
    small = img.convert('RGB').resize((size, size), Image.BOX)
    return make_tileable(small)


def make_tileable(img: Image.Image, border: float = 0.25) -> Image.Image:
    """Seamless tile: blends the image with a copy rolled by half, weighted so each copy's
    edges are hidden. The result wraps without seams."""
    a = np.asarray(img.convert('RGB'), np.float32)
    h, w = a.shape[:2]
    rolled = np.roll(a, (h // 2, w // 2), (0, 1))

    def ramp(n: int) -> np.ndarray:
        t = np.minimum(np.arange(n), np.arange(n)[::-1]) / (n * border)
        return np.clip(t, 0, 1)

    wgt = np.minimum.outer(ramp(h), ramp(w))[..., None]
    out = a * wgt + rolled * (1 - wgt)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def save_png(img: Image.Image, path: str | Path) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
