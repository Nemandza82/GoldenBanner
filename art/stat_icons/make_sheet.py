"""Hero-card stat icons (candidates, not in assets/ yet). Slices the 4x4 Nano Banana sheet
(art/stat_icons/src/icons-<v>.png, green screen) into 16 icons, shrinks each to 16x16 and 20x20 (box
filter, binary alpha, 1 px dark outline restored) and the card frame (src/frame-a.png) to a 9-slice
piece; writes a preview sheet (1x on the dark panel colour + 4x) to <out>/stat_icons_sheet.png and the
single icons to <out>/16/ and <out>/20/.
Usage: python art/stat_icons/make_sheet.py <out_dir> [variant=a]"""
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, 'tools/art')
from slice_sheet import key_green  # noqa: E402

NAMES = ['hp', 'damage', 'attack_speed', 'armor', 'dodge', 'speed', 'range', 'heal_power',
         'gold', 'xp', 'level', 'kills', 'bounty', 'rest', 'greed', 'bravery']
PANEL = (34, 28, 26)
OUTLINE = (24, 16, 12, 255)


def tight(rgba: np.ndarray) -> np.ndarray:
    a = rgba[..., 3] > 0
    n, lab, st, _ = cv2.connectedComponentsWithStats(a.astype(np.uint8), 8)
    keep = np.zeros_like(a)
    for i in range(1, n):
        if st[i, cv2.CC_STAT_AREA] >= 60:
            keep |= lab == i
    ys, xs = np.nonzero(keep)
    out = rgba.copy()
    out[~keep, 3] = 0
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def shrink(rgba: np.ndarray, S: int, thr: int = 110) -> Image.Image:
    im = Image.fromarray(rgba)
    inner = S - 2                                     # room for the outline
    k = inner / max(im.size)
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    # premultiplied box downscale
    arr = np.asarray(im).astype(np.float32)
    a = arr[..., 3:4] / 255
    pm = np.concatenate([arr[..., :3] * a, arr[..., 3:4]], -1)
    small = cv2.resize(pm, (w, h), interpolation=cv2.INTER_AREA)
    al = small[..., 3:4]
    rgb = np.where(al > 0, small[..., :3] / np.maximum(al / 255, 1e-3), 0)
    out = np.zeros((S, S, 4), np.uint8)
    x0, y0 = (S - w) // 2, (S - h) // 2
    out[y0:y0 + h, x0:x0 + w, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    out[y0:y0 + h, x0:x0 + w, 3] = np.where(al[..., 0] >= thr, 255, 0)
    m = out[..., 3] > 0
    ring = cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & ~m
    # only where the art itself had an outline-ish dark edge it already shows; add a thin one for contrast
    out[ring] = OUTLINE
    return Image.fromarray(out)


def main() -> None:
    out_dir = sys.argv[1]
    v = sys.argv[2] if len(sys.argv) > 2 else 'a'
    rgba = key_green(Image.open(f'art/stat_icons/src/icons-{v}.png'))
    H, W = rgba.shape[:2]
    icons = []
    for i, name in enumerate(NAMES):
        r, c = divmod(i, 4)
        cell = rgba[r * H // 4:(r + 1) * H // 4, c * W // 4:(c + 1) * W // 4]
        icons.append((name, tight(cell)))
    for S in (16, 20):
        os.makedirs(f'{out_dir}/{S}', exist_ok=True)
    # the sunburst's thin rays are half transparent after keying: lower alpha cut so they survive
    THR = {'heal_power': 40}
    smalls = {S: [shrink(ic, S, THR.get(n, 110)) for n, ic in icons] for S in (16, 20)}
    for S, ims in smalls.items():
        for (name, _), im in zip(icons, ims):
            im.save(f'{out_dir}/{S}/stat_{name}.png')
    # frame: cut out, scale so the border is ~4 px, 9-slice piece
    fr = key_green(Image.open('art/stat_icons/src/frame-a.png'))
    fr = tight(fr)
    fim = Image.fromarray(fr)
    fw = 120
    fh = round(fim.height * fw / fim.width)
    frame = fim.resize((fw, fh), Image.BOX)
    fa = np.asarray(frame).copy()
    fa[..., 3] = np.where(fa[..., 3] >= 110, 255, 0)
    frame = Image.fromarray(fa)
    frame.save(f'{out_dir}/card_frame_9slice.png')

    # preview sheet
    pad = 16
    colw = 4 * 20 + 24
    sheet_w = len(NAMES) * colw + pad * 2
    sheet = Image.new('RGBA', (sheet_w, 330 + fh * 2 + 40), PANEL + (255,))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 6), 'stat icons (candidate): 1x 16px | 1x 20px | 4x 20px | 4x 16px', fill=(230, 200, 120))
    for i, (name, _) in enumerate(icons):
        x = pad + i * colw
        d.text((x, 24), name, fill=(210, 200, 180))
        sheet.alpha_composite(smalls[16][i], (x, 44))
        sheet.alpha_composite(smalls[20][i], (x + 26, 42))
        sheet.alpha_composite(smalls[20][i].resize((80, 80), Image.NEAREST), (x, 74))
        sheet.alpha_composite(smalls[16][i].resize((64, 64), Image.NEAREST), (x + 8, 164))
    # a sample card row at 1x: icon + fake value text
    y = 246
    d.text((pad, y), 'sample row at 1x:', fill=(230, 200, 120))
    x = pad
    for i in (0, 1, 3, 5, 8, 10, 11, 15):
        sheet.alpha_composite(smalls[16][i], (x, y + 18))
        d.text((x + 20, y + 20), '120', fill=(235, 225, 200))
        x += 64
    # frame 1x and 2x
    y = 300
    d.text((pad, y), 'card frame (9-slice) 1x and 2x:', fill=(230, 200, 120))
    sheet.alpha_composite(frame, (pad, y + 20))
    sheet.alpha_composite(frame.resize((fw * 2, fh * 2), Image.NEAREST), (pad + fw + 30, y + 20))
    sheet.convert('RGB').save(f'{out_dir}/stat_icons_sheet.png')
    print('ok', sheet.size)


if __name__ == '__main__':
    main()
