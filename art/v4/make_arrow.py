"""Hand-placed 14x5 arrow projectile (points east), colors sampled from the AI arrow art/v4/arrow.png."""
from PIL import Image
C = {'.': None, 'o': (24, 20, 24), 'w': (214, 204, 182), 'v': (150, 140, 124), 's': (126, 86, 50),
     'd': (82, 54, 32), 'h': (98, 100, 110), 'H': (168, 172, 182)}
ROWS = [
    "vw........o...",
    ".vw.......Hho.",
    "dsssssssssshHo",
    ".vw.......hho.",
    "vw........o...",
]
img = Image.new("RGBA", (len(ROWS[0]), len(ROWS)), (0, 0, 0, 0))
for y, r in enumerate(ROWS):
    for x, ch in enumerate(r):
        if C[ch]:
            img.putpixel((x, y), C[ch] + (255,))
import sys
img.save(sys.argv[1])
