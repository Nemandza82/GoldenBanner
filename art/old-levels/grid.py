"""Grid overlay for reading source coordinates: python grid.py out.png key... (art/env/src/<key>-v3.png),
draws the measure.json footprint diamond (magenta), anchor and door (cyan)."""
import json, sys
from PIL import Image, ImageDraw
M = json.load(open('art/old-levels/measure.json'))
ims = []
for k in sys.argv[2:]:
    im = Image.open(f'art/env/src/{k}-v3.png').convert('RGB')
    d = ImageDraw.Draw(im)
    for v in range(0, 2048, 100):
        c = (255, 255, 255) if v % 500 == 0 else (120, 120, 120)
        d.line([(v, 0), (v, 2047)], fill=c, width=2); d.line([(0, v), (2047, v)], fill=c, width=2)
    if k in M:
        (cx, cy), (dx, dy), (fx, fy) = M[k]['anchor'], M[k]['door'], M[k]['foot_src']
        d.polygon([(cx - fx, cy), (cx, cy - fy), (cx + fx, cy), (cx, cy + fy)], outline=(255, 0, 255), width=8)
        d.ellipse((cx - 16, cy - 16, cx + 16, cy + 16), fill=(255, 0, 255))
        d.ellipse((dx - 18, dy - 18, dx + 18, dy + 18), outline=(0, 255, 255), width=8)
    ims.append(im.resize((1000, 1000)))
s = Image.new('RGB', (2000, 1000 * ((len(ims) + 1) // 2)))
for i, im in enumerate(ims):
    s.paste(im, ((i % 2) * 1000, (i // 2) * 1000))
s.save(sys.argv[1])
