"""Paint everything above row Y (optionally only in x range) pure green: removes faded ghost copies drawn above a row.
python art/v7/clean_top.py <in> <out> <y> [x0,x1]"""
import sys
from PIL import Image, ImageDraw
im = Image.open(sys.argv[1]).convert('RGB'); y = int(sys.argv[3])
x0, x1 = map(int, sys.argv[4].split(',')) if len(sys.argv) > 4 else (0, im.width)
ImageDraw.Draw(im).rectangle((x0, 0, x1, y), fill=(0, 255, 0)); im.save(sys.argv[2])
