"""Removes the painted chimney smoke from a green-screen source (the game draws animated smoke,
scripts/building_smoke.gd). Inside a box (source px, above the chimney cap, only sky behind the
smoke): grey low-saturation pixels and green-tinted smoke edges become pure #00FF00.
Originals with smoke: art/old-levels/src/smoky/.
Usage: python art/old-levels/desmoke.py (all BOXES) -> art/env/src/<key>-v3.png"""
import cv2
import numpy as np
from PIL import Image

BOXES = {  # key: (x0, y0, x1, y1) in source px
    'tavern_l1': (1100, 100, 1640, 495),
    'marketplace_l1': (1400, 60, 1620, 300),
    'marketplace_l3': (1060, 20, 1280, 255),
}
for k, (x0, y0, x1, y1) in BOXES.items():
    rgb = np.array(Image.open(f'art/old-levels/src/smoky/{k}.png').convert('RGB'))
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV).astype(int)
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    grey = (hsv[..., 1] < 70) & (hsv[..., 2] > 55)
    tint = (hsv[..., 0] >= 35) & (hsv[..., 0] <= 85) & (hsv[..., 1] < 235)
    m = np.zeros(rgb.shape[:2], bool)
    m[y0:y1, x0:x1] = (grey | tint)[y0:y1, x0:x1]
    out = rgb.copy()
    out[m] = (0, 255, 0)
    sky = m
    Image.fromarray(out).save(f'art/env/src/{k}-v3.png')
    print(k, int(m.sum()), 'px inpainted,', int(sky.sum()), 'to sky')
