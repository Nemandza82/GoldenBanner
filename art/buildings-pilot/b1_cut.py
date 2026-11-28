"""B1: cut the ground plinth off a building source with a script (no AI).

Per building (source px of art/env/src/<kind>-v2.png): a wall-base polyline (everything above it
is the building) and generous hulls around props standing on the plinth. Inside the hulls,
OpenCV GrabCut + a colour test separates wood/metal props from the grey paving. Everything else
that is not green (slab top, side faces, paving) becomes green. The result is a green-screen PNG
at source resolution, so the standard export (tools/art/export_buildings.py logic) applies.
Usage: python art/buildings-pilot/b1_cut.py <kind> <out.png> [--src path] [--mirror]
"""
import sys
import cv2
import numpy as np
from PIL import Image

CONFIG = {
    'tavern': {
        'base': [(0, 1300), (440, 1330), (610, 1405), (760, 1432), (930, 1492), (1000, 1515),
                 (1060, 1475), (1300, 1415), (1650, 1385), (1880, 1335), (1960, 1335),
                 (1960, 1000), (2048, 1000)],
        'props': [
            [(112, 1408), (200, 1330), (300, 1322), (360, 1290), (372, 1245), (400, 1245),
             (410, 1320), (565, 1350), (565, 1460), (410, 1470), (405, 1555), (340, 1555),
             (300, 1530), (170, 1505), (112, 1455)],
            [(450, 1495), (590, 1470), (600, 1420), (640, 1420), (650, 1480), (735, 1500),
             (735, 1590), (720, 1600), (560, 1630), (450, 1630)],
            [(840, 1380), (960, 1370), (960, 1520), (840, 1520)],
            [(1050, 1340), (1290, 1330), (1290, 1530), (1050, 1530)],
            [(1240, 1450), (1320, 1405), (1420, 1360), (1450, 1290), (1490, 1290), (1520, 1370),
             (1680, 1390), (1700, 1470), (1660, 1600), (1500, 1650), (1440, 1660), (1300, 1640),
             (1240, 1560)],
            [(1520, 1360), (1640, 1320), (1740, 1305), (1760, 1240), (1800, 1240), (1810, 1310),
             (1940, 1330), (2010, 1400), (2025, 1480), (1960, 1510), (1900, 1530), (1760, 1560),
             (1700, 1560), (1680, 1430)],
        ],
    },
    'castle': {
        'paving_test': False,
        'base': [(0, 1300), (140, 1300), (150, 1390), (1027, 1752), (1150, 1692), (1150, 1600), (1333, 1522),
                 (1600, 1422), (1850, 1292), (1850, 1240), (2048, 1240)],
        'props': [
            [(1100, 1440), (1220, 1440), (1220, 1752), (1100, 1752)],   # left brazier
            [(1445, 1320), (1590, 1320), (1590, 1575), (1445, 1575)],   # right brazier
        ],
    },
    'guild_warrior': {
        'paving_test': False,
        'base': [(0, 1290), (55, 1290), (60, 1335), (350, 1475), (460, 1490), (750, 1500),
                 (830, 1495), (1180, 1495), (1185, 1430), (1450, 1405), (1600, 1330),
                 (1830, 1270), (1835, 1150), (2048, 1150)],
        'props': [],
    },
    'blacksmith': {
        'paving_test': False,
        'base': [(0, 1330), (60, 1340), (100, 1400), (310, 1450), (550, 1420), (700, 1400),
                 (1050, 1395), (1330, 1460), (1460, 1460), (1600, 1475), (1720, 1475),
                 (1800, 1410), (1890, 1400), (1900, 1250), (2048, 1250)],
        'props': [[(985, 1370), (1255, 1370), (1255, 1600), (985, 1600)]],   # anvil
    },
    'lair': {
        'paving_test': False,
        'base': [(0, 1380), (80, 1390), (120, 1425), (470, 1585), (560, 1610), (820, 1605),
                 (850, 1470), (900, 1425), (1290, 1425), (1320, 1475), (1330, 1600),
                 (1500, 1600), (1600, 1592), (1920, 1442), (1930, 1300), (2048, 1300)],
        'props': [],
    },
}


def main() -> None:
    kind, out = sys.argv[1], sys.argv[2]
    src = sys.argv[sys.argv.index('--src') + 1] if '--src' in sys.argv else f'art/env/src/{kind}-v2.png'
    cfg = CONFIG[kind]
    img = np.asarray(Image.open(src).convert('RGB'))
    H, W = img.shape[:2]
    r, g, b = [img[..., i].astype(int) for i in range(3)]
    green = (g > 70) & (g > r * 1.3 + 10) & (g > b * 1.3 + 10)

    def poly(pts):
        m = np.zeros((H, W), np.uint8)
        cv2.fillPoly(m, [np.array(pts, np.int32)], 1)
        return m.astype(bool)

    building = poly([(0, 0), (W, 0)] + cfg['base'][::-1])
    prop = np.zeros((H, W), bool)
    for p in cfg['props']:
        prop |= poly(p)
    prop &= ~building

    hsv = cv2.cvtColor(img, cv2.COLOR_RGB2HSV)
    mask = np.full((H, W), cv2.GC_BGD, np.uint8)
    mask[prop & ~green] = cv2.GC_PR_FGD
    wood = (hsv[..., 1] > 120) & (hsv[..., 2] > 60)
    mask[prop & wood & ~green] = cv2.GC_FGD
    mask[building & ~green] = cv2.GC_FGD
    bgd, fgd = np.zeros((1, 65)), np.zeros((1, 65))
    cv2.grabCut(img, mask, None, bgd, fgd, 6, cv2.GC_INIT_WITH_MASK)
    keep = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)) & ~green
    # Leftover paving inside prop hulls: grey, unsaturated, not near-black outline, not flame.
    paving = (hsv[..., 1] < 95) & (hsv[..., 2] > 38) & (hsv[..., 2] < 200) & prop
    if cfg.get('paving_test', True):
        keep &= ~paving | building
    keep = cv2.morphologyEx(keep.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    keep = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(keep, 8)
    keep = np.isin(lab, [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] > 1500]) & ~green

    res = np.zeros_like(img); res[:] = (0, 255, 0)
    res[keep] = img[keep]
    o = Image.fromarray(res)
    if '--mirror' in sys.argv:
        o = o.transpose(Image.FLIP_LEFT_RIGHT)
    o.save(out)
    print(kind, 'kept', int(keep.sum()))


if __name__ == '__main__':
    main()
