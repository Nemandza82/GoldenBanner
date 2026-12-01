"""Exports the hero-card stat icons and the card frame into assets/ui (provisionally approved 2026-12-01).
  assets/ui/stats/<id>.png      16x16
  assets/ui/stats/20/<id>.png   20x20
  assets/ui/card_frame_9slice.png  (9-slice margins: see MARGINS, also printed)
Sources: art/stat_icons/src/icons-a.png (4x4 sheet, order in make_sheet.NAMES), notice-a.png (eye, top-right
option), frame-a.png. Shrinking: make_sheet.shrink (premultiplied box, binary alpha, 1 px dark outline).
Usage: python art/stat_icons/export.py"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, 'art/stat_icons')
sys.path.insert(0, 'tools/art')
from make_sheet import NAMES, shrink, tight  # noqa: E402
from slice_sheet import key_green  # noqa: E402

ID = {'heal_power': 'heal', 'rest': 'regen'}          # sheet name -> game id
THR = {'heal_power': 40}                               # half-transparent sunburst rays
NOTICE_BOX = (1050, 250, 2000, 720)                    # eye option 2 (top right) in notice-a.png
FRAME_W = 120
# 9-slice margins of card_frame_9slice.png (px): left, top, right, bottom. Corners hold the gold ornaments;
# the edges between them are uniform iron with rivets (stretch or tile).
MARGINS = (14, 16, 14, 16)
# the painted divider (gold line + diamond across the middle) is cut out of the frame into its own
# piece (card_divider.png, drawn between table sections) and the fill behind it is restored, so the
# frame centre is plain and stretches cleanly
DIVIDER_PAD = 3


def main() -> None:
    os.makedirs('assets/ui/stats/20', exist_ok=True)
    rgba = key_green(Image.open('art/stat_icons/src/icons-a.png'))
    H, W = rgba.shape[:2]
    icons = []
    for i, name in enumerate(NAMES):
        r, c = divmod(i, 4)
        icons.append((ID.get(name, name), tight(rgba[r * H // 4:(r + 1) * H // 4, c * W // 4:(c + 1) * W // 4]),
                      THR.get(name, 110)))
    eye = key_green(Image.open('art/stat_icons/src/notice-a.png'))
    x0, y0, x1, y1 = NOTICE_BOX
    icons.append(('notice', tight(eye[y0:y1, x0:x1]), 110))
    for gid, ic, thr in icons:
        shrink(ic, 16, thr).save(f'assets/ui/stats/{gid}.png')
        shrink(ic, 20, thr).save(f'assets/ui/stats/20/{gid}.png')
    fr = Image.fromarray(tight(key_green(Image.open('art/stat_icons/src/frame-a.png'))))
    fh = round(fr.height * FRAME_W / fr.width)
    frame = fr.resize((FRAME_W, fh), Image.BOX)
    fa = np.asarray(frame).copy()
    fa[..., 3] = np.where(fa[..., 3] >= 110, 255, 0)
    inner = fa[MARGINS[1]:fh - MARGINS[3], MARGINS[0]:FRAME_W - MARGINS[2]].astype(int)
    gold = (inner[..., 0] > 90) & (inner[..., 0] > inner[..., 2] + 30)
    rows = np.nonzero(gold.sum(1) > 10)[0] + MARGINS[1]
    if len(rows):
        r0, r1 = rows.min() - DIVIDER_PAD, rows.max() + DIVIDER_PAD + 1
        x0, x1 = MARGINS[0] - 2, FRAME_W - MARGINS[2] + 2
        div = fa[r0:r1, x0:x1].copy()
        Image.fromarray(div).save('assets/ui/card_divider.png')
        # the frame is uniform vertically there: repeat the full-width rows just above the divider
        # (border, rivet-free stretch and fill) over its rows, ends included
        fill = fa[r0 - 6:r0 - 2].copy()
        for y in range(r0, r1):
            fa[y] = fill[(y - r0) % len(fill)]
    Image.fromarray(fa).save('assets/ui/card_frame_9slice.png')
    print(len(icons), 'icons; frame', (FRAME_W, fh), 'margins l,t,r,b =', MARGINS)


if __name__ == '__main__':
    main()
