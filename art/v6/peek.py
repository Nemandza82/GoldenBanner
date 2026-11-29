"""Stack images (resized to one width, labelled) into one preview: python art/v6/peek.py out.png a.png b.png ... [--w 1600]"""
import sys
from PIL import Image, ImageDraw, ImageFont
args = sys.argv[1:]; W = 1600
if '--w' in args: i = args.index('--w'); W = int(args[i + 1]); del args[i:i + 2]
out, files = args[0], args[1:]
ims = []
for f in files:
    im = Image.open(f).convert('RGB'); im = im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)
    ImageDraw.Draw(im).text((4, 2), f.split('/')[-1], fill=(255, 0, 255), font=ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf', 22)); ims.append(im)
c = Image.new('RGB', (W, sum(i.height for i in ims)), 0); y = 0
for i in ims: c.paste(i, (0, y)); y += i.height
c.save(out)
