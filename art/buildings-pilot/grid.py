import sys
from PIL import Image, ImageDraw
src, out, x0, y0, x1, y1 = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:7])
im = Image.open(src).convert('RGB')
box = (x0, y0, x1, y1)
c = im.crop(box); d = ImageDraw.Draw(c)
for x in range((x0 // 50 + 1) * 50, x1, 50):
    d.line([(x - x0, 0), (x - x0, c.height)], fill=(255, 0, 255) if x % 100 == 0 else (0, 200, 255))
    if x % 100 == 0: d.text((x - x0 + 2, 2), str(x), fill=(255, 255, 0), font_size=16)
for y in range((y0 // 50 + 1) * 50, y1, 50):
    d.line([(0, y - y0), (c.width, y - y0)], fill=(255, 0, 255) if y % 100 == 0 else (0, 200, 255))
    if y % 100 == 0: d.text((2, y - y0 + 2), str(y), fill=(255, 255, 0), font_size=16)
c.save(out)
