"""Review sheets for the auto-detected lights: original sprite x3 with numbered light points
(red torch, yellow candle, cyan window, magenta forge). Usage: light_review.py <out.png> key..."""
import json, sys
from PIL import Image, ImageDraw
COL = {'torch': (255, 40, 40), 'candle': (255, 230, 0), 'den_torch': (255, 120, 0), 'lantern': (255, 255, 120),
       'window': (0, 230, 255), 'forge': (255, 0, 255)}
ims = []
for k in sys.argv[2:]:
    im = Image.open(f'assets/buildings/{k}.png').convert('RGBA')
    bg = Image.new('RGBA', im.size, (40, 40, 40, 255)); bg.alpha_composite(im)
    bg = bg.resize((im.width * 3, im.height * 3), Image.NEAREST)
    d = ImageDraw.Draw(bg)
    L = json.load(open(f'assets/buildings/{k}_lights.json'))
    for i, e in enumerate(L):
        if e.get('off'):
            continue
        x, y = e['pos'][0] * 3, e['pos'][1] * 3
        c = COL.get(e['kind'], (255, 255, 255))
        d.ellipse((x - 7, y - 7, x + 7, y + 7), outline=c, width=2)
        d.text((x + 8, y - 6), str(i), fill=c, stroke_width=2, stroke_fill=(0, 0, 0))
    d.text((4, 4), k, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
    ims.append(bg)
W = sum(i.width for i in ims); H = max(i.height for i in ims)
s = Image.new('RGBA', (W, H), (20, 20, 20, 255)); x = 0
for i in ims:
    s.alpha_composite(i, (x, 0)); x += i.width
s.save(sys.argv[1])
