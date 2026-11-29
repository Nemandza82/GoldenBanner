"""Hand-placed 14x7 fire bolt projectile (points east): white-hot head, orange body, red tapering tail,
and a 1 px dark-ember rim as the glow (binary alpha, like every sprite). Usage: python art/v5/make_firebolt.py out.png"""
import sys
from PIL import Image
C = {'.': None, 'r': (92, 30, 18), 'R': (150, 44, 20), 'o': (214, 96, 28), 'O': (246, 150, 44),
     'y': (255, 208, 92), 'w': (255, 246, 214)}
ROWS = [
    "......rrRRr...",
    "..rrRRoooOOr..",
    "rRRooOOOyyyOr.",
    ".RooOOyyywwwyr",
    "rRRooOOOyyyOr.",
    "..rrRRoooOOr..",
    "......rrRRr...",
]
img = Image.new("RGBA", (len(ROWS[0]), len(ROWS)), (0, 0, 0, 0))
for y, r in enumerate(ROWS):
    for x, ch in enumerate(r):
        if C[ch]:
            img.putpixel((x, y), C[ch] + (255,))
img.save(sys.argv[1])
