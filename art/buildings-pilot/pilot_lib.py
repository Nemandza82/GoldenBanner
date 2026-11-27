"""Helpers for the tavern pilot (export identical to tools/art/export_buildings.py)."""
import sys
sys.path.insert(0, 'tools/art')
from PIL import Image
from slice_sheet import key_green, find_sprites
import numpy as np


def crop_keyed(src):
    rgba = key_green(src if isinstance(src, Image.Image) else Image.open(src))
    boxes = find_sprites(rgba, 40)
    x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
    x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
    return Image.fromarray(rgba[y0:y1, x0:x1])


def export(src, w=215, out=None):
    spr = crop_keyed(src)
    h = round(spr.height * w / spr.width)
    spr = spr.resize((w, h), Image.LANCZOS)
    a = np.asarray(spr.getchannel('A'))
    spr.putalpha(Image.fromarray(np.where(a >= 110, 255, 0).astype(np.uint8)))
    if out:
        spr.save(out)
    return spr
