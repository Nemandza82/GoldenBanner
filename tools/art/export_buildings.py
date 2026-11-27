"""Cuts the AI building sprites (art/env/src/<name>-v2.png, green screen) into
assets/buildings/<name>.png at the given in-game width."""
import sys
sys.path.insert(0, 'tools/art')
from PIL import Image
from slice_sheet import key_green, find_sprites
import numpy as np, os

WIDTH = {'castle': 250, 'guild_warrior': 215, 'tavern': 215, 'blacksmith': 195, 'lair': 225}
os.makedirs('assets/buildings', exist_ok=True)
for old in os.listdir('assets/buildings'):
    if old.endswith('.png') and old[:-4] not in WIDTH:
        os.remove(os.path.join('assets/buildings', old))
for name, w in WIDTH.items():
    rgba = key_green(Image.open(f'art/env/src/{name}-v2.png'))
    boxes = find_sprites(rgba, 40)
    # union of all blobs (smoke, flags may be detached)
    x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
    x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
    spr = Image.fromarray(rgba[y0:y1, x0:x1])
    h = round(spr.height * w / spr.width)
    spr = spr.resize((w, h), Image.LANCZOS)
    a = np.asarray(spr.getchannel('A')); spr.putalpha(Image.fromarray(np.where(a >= 110, 255, 0).astype(np.uint8)))
    spr.save(f'assets/buildings/{name}.png')
    print(name, spr.size)
