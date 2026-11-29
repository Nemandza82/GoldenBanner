import sys, glob
from PIL import Image, ImageDraw
files = sys.argv[2:]
th = 380
ims = [(f, Image.open(f).convert('RGB')) for f in files]
cols = 5
rows = (len(ims) + cols - 1) // cols
sheet = Image.new('RGB', (cols * th, rows * (th + 14)), (40, 40, 40))
d = ImageDraw.Draw(sheet)
for i, (f, im) in enumerate(ims):
    im.thumbnail((th, th))
    x, y = (i % cols) * th, (i // cols) * (th + 14)
    sheet.paste(im, (x, y + 14)); d.text((x + 2, y), f.split('/')[-1], fill=(255, 255, 255))
sheet.save(sys.argv[1])
