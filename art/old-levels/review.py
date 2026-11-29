"""Review sheet: rows of images (paths), each 480 px. Usage: python review.py out.png "a.png,b.png;c.png,..." """
import sys
from PIL import Image
rows = [r.split(',') for r in sys.argv[2].split(';')]
S = 480
sheet = Image.new('RGB', (S * max(len(r) for r in rows), S * len(rows)), (40, 40, 40))
for j, r in enumerate(rows):
    for i, p in enumerate(r):
        sheet.paste(Image.open(p).convert('RGB').resize((S, S)), (i * S, j * S))
sheet.save(sys.argv[1])
