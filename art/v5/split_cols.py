"""Paint green into a sheet so touching frames separate.
Usage: python art/v5/split_cols.py in.png out.png <x | x0,y0,x1,y1> ...  (x = full-height 5 px column)"""
import sys
from PIL import Image, ImageDraw
im = Image.open(sys.argv[1]).convert('RGB'); d = ImageDraw.Draw(im)
for a in sys.argv[3:]:
    v = list(map(int, a.split(',')))
    d.rectangle((v[0] - 2, 0, v[0] + 2, im.height) if len(v) == 1 else tuple(v), fill=(0, 255, 0))
im.save(sys.argv[2])
