"""Zoomed view of a sprite with its light entries labelled (index:kind). python light_view.py out.png key..."""
import json, sys
from PIL import Image, ImageDraw
Z = 4
tiles = []
for k in sys.argv[2:]:
    im = Image.open(f'assets/buildings/{k}.png').convert('RGBA')
    bg = Image.new('RGBA', im.size, (30, 30, 30, 255)); bg.alpha_composite(im)
    bg = bg.resize((im.width * Z, im.height * Z), Image.NEAREST); d = ImageDraw.Draw(bg)
    m = json.load(open(f'assets/buildings/{k}_meta.json'))
    dx, dy = m['anchor'][0] + m['door'][0], m['anchor'][1] + m['door'][1]
    d.ellipse((dx * Z - 6, dy * Z - 6, dx * Z + 6, dy * Z + 6), fill=(255, 255, 0))
    for i, e in enumerate(json.load(open(f'assets/buildings/{k}_lights.json'))):
        x, y = e['pos'][0] * Z, e['pos'][1] * Z
        c = (128, 128, 128) if e.get('off') else {'torch': (255, 0, 0), 'lantern': (255, 255, 0), 'window': (0, 200, 255), 'forge': (255, 0, 255)}.get(e['kind'], (255, 255, 255))
        d.ellipse((x - 10, y - 10, x + 10, y + 10), outline=c, width=3)
        d.text((x + 12, y - 6), f"{i}", fill=c)
    tiles.append(bg)
W = sum(t.width for t in tiles); H = max(t.height for t in tiles)
s = Image.new('RGB', (W, H)); x = 0
for t in tiles: s.paste(t, (x, 0)); x += t.width
s.save(sys.argv[1])
