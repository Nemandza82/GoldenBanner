"""Compose a one-row sheet from grid cells of other one-row sheets (frames picked from several tries).
python art/v7/mix.py <out.png> <sheet.png:col[:factor]> ...
factor rescales that cell (the tries draw the figure at different sizes; measure body heights first). Cells are cut from the 4x1 grid, padded to one cell size on green, pasted left to right. The scale of all
source sheets must match (same template, same output size): check with art/v6/fit.py after slicing."""
import sys
from PIL import Image
out, specs = sys.argv[1], sys.argv[2:]
cells = []
for s in specs:
    p = s.split(':'); im = Image.open(p[0]).convert('RGB'); c = int(p[1]); f = float(p[2]) if len(p) > 2 else 1.0
    w = im.width / 4; cell = im.crop((round(c * w), 0, round((c + 1) * w), im.height))
    if f != 1.0: cell = cell.resize((round(cell.width * f), round(cell.height * f)), Image.LANCZOS)
    cells.append(cell)
W, H = max(c.width for c in cells), max(c.height for c in cells)
o = Image.new('RGB', (W * len(cells), H), (0, 255, 0))
for i, c in enumerate(cells): o.paste(c, (i * W + (W - c.width) // 2, H - c.height))
o.save(out); print(out, o.size)
