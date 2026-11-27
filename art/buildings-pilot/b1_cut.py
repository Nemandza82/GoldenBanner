"""B1: cut the ground plinth off the tavern source with a script (no AI).

Hand-placed hints (source px of art/env/src/tavern-v2.png) -> OpenCV GrabCut separates the
building and its props (tables, benches, barrel) from the paving/plinth. Result: green-screen
PNG at source resolution, so the standard export (export_buildings.py) applies unchanged.
Usage: python art/buildings-pilot/b1_cut.py <src.png> <out.png> [--mirror] [--shadow]
"""
import sys
import cv2
import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
mirror = '--mirror' in sys.argv
shadow = '--shadow' in sys.argv

img = np.asarray(Image.open(src).convert('RGB'))
H, W = img.shape[:2]
r, g, b = [img[..., i].astype(int) for i in range(3)]
green = (g > 70) & (g > r * 1.3 + 10) & (g > b * 1.3 + 10)

def poly(pts):
    m = np.zeros((H, W), np.uint8)
    cv2.fillPoly(m, [np.array(pts, np.int32)], 1)
    return m.astype(bool)

# Building mass: everything above the wall-base line (left wall, front corner, porch back wall).
building = poly([(0, 0), (W, 0), (W, 990), (1960, 990), (1700, 1180), (1330, 1330),
                 (1040, 1480), (1000, 1500), (930, 1470), (760, 1400), (610, 1345),
                 (440, 1290), (0, 1290)])
# Props standing on the plinth (generous hulls, GrabCut trims the paving out of them).
props = [
    [(112, 1408), (200, 1330), (300, 1322), (360, 1290), (372, 1245), (400, 1245), (410, 1320),
     (565, 1350), (565, 1460), (410, 1470), (405, 1555), (340, 1555), (300, 1530), (170, 1505),
     (112, 1455)],                                             # left table + bench
    [(450, 1495), (590, 1470), (600, 1420), (640, 1420), (650, 1480), (735, 1500), (735, 1590),
     (720, 1600), (560, 1630), (450, 1630)],                   # front bench with mug
    [(840, 1380), (960, 1370), (960, 1520), (840, 1520)],      # barrel
    [(1050, 1340), (1290, 1330), (1290, 1530), (1050, 1530)],  # bench at the wall
    [(1240, 1450), (1320, 1405), (1420, 1360), (1450, 1290), (1490, 1290), (1520, 1370),
     (1680, 1390), (1700, 1470), (1660, 1600), (1500, 1650), (1440, 1660), (1300, 1640),
     (1240, 1560)],                                            # middle table + benches
    [(1520, 1360), (1640, 1320), (1740, 1305), (1760, 1240), (1800, 1240), (1810, 1310),
     (1940, 1330), (2010, 1400), (2025, 1480), (1960, 1510), (1900, 1530), (1760, 1560),
     (1700, 1560), (1680, 1430)],                              # right table + bench + post
]
prop = np.zeros((H, W), bool)
for p in props:
    prop |= poly(p)

mask = np.full((H, W), cv2.GC_BGD, np.uint8)
mask[~green] = cv2.GC_PR_BGD
mask[prop & ~green] = cv2.GC_PR_FGD
mask[building & ~green] = cv2.GC_FGD
# Sure background: the plinth's side faces/rim and the open paving away from the props.
sure_bg = poly([(30, 1455), (140, 1500), (440, 1650), (1000, 1925), (1560, 1650), (1960, 1490),
                (2030, 1475), (2048, 2048), (0, 2048)])
sure_bg |= poly([(420, 1660), (760, 1610), (760, 1500), (850, 1530), (1000, 1560), (1240, 1560),
                 (1300, 1650), (1440, 1680), (1600, 1640), (1000, 1925)])
sure_bg |= poly([(560, 1350), (600, 1360), (600, 1420), (560, 1470)])
mask[sure_bg & ~prop & ~green] = cv2.GC_BGD
mask[sure_bg & prop & ~green] = cv2.GC_PR_BGD
# Strong FG seeds in prop cores (table tops, candles) so GrabCut keeps the wood.
hsv = cv2.cvtColor(img, cv2.COLOR_RGB2HSV)
wood = (hsv[..., 1] > 120) & (hsv[..., 2] > 60)
mask[prop & wood & ~green] = cv2.GC_FGD
bgd, fgd = np.zeros((1, 65), np.float64), np.zeros((1, 65), np.float64)
cv2.grabCut(img, mask, None, bgd, fgd, 6, cv2.GC_INIT_WITH_MASK)
keep = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)) & ~green
# Clean: drop specks, close pinholes, keep only blobs connected to something big.
keep = cv2.morphologyEx(keep.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
keep = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
n, lab, st, _ = cv2.connectedComponentsWithStats(keep, 8)
keep = np.isin(lab, [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] > 1500]) & ~green

res = np.zeros_like(img); res[:] = (0, 255, 0)
res[keep] = img[keep]
if shadow:
    # Soft contact shadow: a dark band just below kept pixels, drawn on the green screen only
    # where nothing is kept. It is keyed out by export (only near-black pixels survive), so it
    # shows as a thin dark ground line under walls and legs.
    k = keep.astype(np.uint8)
    below = np.zeros_like(k); below[6:] = k[:-6]
    contact = (cv2.dilate(below, np.ones((5, 15), np.uint8)) > 0) & ~keep & ~building
    res[contact] = (22, 20, 16)
outimg = Image.fromarray(res)
if mirror:
    outimg = outimg.transpose(Image.FLIP_LEFT_RIGHT)
outimg.save(out)
print('kept', keep.sum(), 'px')
