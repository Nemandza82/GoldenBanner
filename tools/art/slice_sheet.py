"""Cut sprites out of an AI-generated sheet on a flat green background.

Step 1, index:  python tools/art/slice_sheet.py <sheet.png> --index <contact.png>
    Finds every sprite blob, numbers them in reading order and writes a contact sheet.
Step 2, pick:   python tools/art/slice_sheet.py <sheet.png> --out <dir> --pick "walk_S:4-7;walk_E:9,10,12f"
    Writes <dir>/<anim>_<dir>_<i>.png. Indices refer to step 1; "f" flips the frame horizontally.
    All frames get the same cell size and are bottom-center aligned (feet on the same line).

Options: --scale N   downscale factor (box filter) from sheet pixels to game pixels
         --cell W,H  output cell size in game pixels (default: fits the picked frames)
         --min-h PX  ignore blobs shorter than this in sheet pixels (text labels)
         --tight     save every pick tightly cropped (props, icons) instead of in a shared cell
         --despeckle N  drop detached specks smaller than N game pixels from each frame
         --grid C,R  treat the sheet as C columns x R rows: everything in a cell is one sprite
                     (keeps dropped weapons, coins and other detached bits with their frame)
         --isolate   blank pixels inside a sprite's box that belong to another sprite
                     (a neighbour's raised staff or swung weapon reaching over this frame)
         --register x|xy|feet  keep the body still across the frames of each anim: every frame after the
                     first is shifted (x only; x and y for flyers; or "feet": x, and y from the lowest body
                     pixel, for a tongue or claw reaching below the feet) so its body core overlaps the
                     first frame's. Without it frames are centred on their bounding box, so a breath
                     of fire, a tongue or a swung weapon that widens the box makes the body jump.
"""
import argparse
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw


def key_green(img: Image.Image) -> np.ndarray:
    """RGBA array with the green screen (incl. darker green shadows) made transparent."""
    a = np.asarray(img.convert("RGB")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 70) & (g > r * 1.3 + 10) & (g > b * 1.3 + 10)
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    out[..., :3] = a
    # Despill: pull green down to the max of red/blue on remaining edge pixels.
    spill = ~bg & (g > np.maximum(r, b))
    out[..., 1][spill] = np.maximum(r, b)[spill]
    out[..., 3] = np.where(bg, 0, 255)
    # Drop 1-px green fringe by eroding alpha once.
    out[..., 3] = cv2.erode(out[..., 3], np.ones((3, 3), np.uint8))
    return out


def find_sprites(rgba: np.ndarray, min_h: int) -> list[tuple[int, int, int, int]]:
    alpha = (rgba[..., 3] > 0).astype(np.uint8)
    # Close small gaps so a detached sword tip or tail stays with its body.
    alpha = cv2.morphologyEx(alpha, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, _, stats, _ = cv2.connectedComponentsWithStats(alpha, 8)
    boxes = [(x, y, x + w, y + h) for x, y, w, h, area in stats[1:] if h >= min_h and area > 400]
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows: list[list] = []
    for b in boxes:
        cy = (b[1] + b[3]) / 2
        if rows and abs(cy - rows[-1][0]) < (b[3] - b[1]) * 0.45:
            rows[-1][1].append(b)
        else:
            rows.append([cy, [b]])
    return [b for _, row in rows for b in sorted(row, key=lambda b: b[0])]


def sprite_masks(rgba: np.ndarray, sprites: list, grid: tuple | None) -> list[np.ndarray]:
    """Per sprite: boolean mask (box-sized) of the pixels whose blob belongs to that sprite."""
    alpha = (rgba[..., 3] > 0).astype(np.uint8)
    if grid is None:
        alpha = cv2.morphologyEx(alpha, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lab, stats, _ = cv2.connectedComponentsWithStats(alpha, 8)
    H, W = alpha.shape
    out = []
    for x0, y0, x1, y1 in sprites:
        ids = []
        for j in range(1, n):
            x, y, w, h = stats[j, :4]
            if grid is None:
                inside = x >= x0 and y >= y0 and x + w <= x1 and y + h <= y1
            else:
                c, r = grid
                inside = (int((y + h / 2) / H * r) == int(((y0 + y1) / 2) / H * r)
                          and int((x + w / 2) / W * c) == int(((x0 + x1) / 2) / W * c))
            if inside:
                ids.append(j)
        out.append(np.isin(lab[y0:y1, x0:x1], ids))
    return out


def grid_sprites(rgba: np.ndarray, cols: int, rows: int) -> list[tuple[int, int, int, int]]:
    """One box per grid cell: union of all blobs whose centre lies in that cell."""
    alpha = (rgba[..., 3] > 0).astype(np.uint8)
    n, _, stats, _ = cv2.connectedComponentsWithStats(alpha, 8)
    H, W = alpha.shape
    cells: dict[tuple[int, int], list[int]] = {}
    for x, y, w, h, area in stats[1:]:
        if area < 60:
            continue
        key = (min(int((y + h / 2) / H * rows), rows - 1), min(int((x + w / 2) / W * cols), cols - 1))
        b = cells.get(key)
        cells[key] = [x, y, x + w, y + h] if b is None else [min(b[0], x), min(b[1], y), max(b[2], x + w), max(b[3], y + h)]
    return [tuple(cells[k]) for k in sorted(cells)]


def body_mask(a: np.ndarray, tongue: bool = False) -> np.ndarray:
    """Opaque pixels minus drawn fire (and pink tongue pixels with tongue=True)."""
    r, g, b = (a[..., i].astype(int) for i in range(3))
    m = (a[..., 3] > 0) & ~((r > 190) & (g > 90) & (b < 110) & (r - b > 110))
    if tongue:
        m &= ~((r > 130) & (r - g > 55) & (abs(g - b) < 15))
    return m


def body_core(a: np.ndarray) -> np.ndarray:
    """body_mask eroded so thin parts (tongues, arrows, staffs, claws) drop out."""
    m = body_mask(a).astype(np.uint8)
    core = cv2.erode(m, np.ones((5, 5), np.uint8))
    return (core if core.sum() > 0.25 * m.sum() else m).astype(bool)


def register(ref: np.ndarray, ref_pos: tuple, m: np.ndarray, pos: tuple, xy: bool, rad: int) -> tuple:
    """Position near `pos` where mask m overlaps ref (placed at ref_pos) best (IoU); ties keep the smaller move."""
    H = max(ref_pos[1] + ref.shape[0], pos[1] + m.shape[0]) + 2 * rad
    W = max(ref_pos[0] + ref.shape[1], pos[0] + m.shape[1]) + 2 * rad
    a = np.zeros((H + rad, W + rad), np.float32)
    a[ref_pos[1] + rad:ref_pos[1] + rad + ref.shape[0], ref_pos[0] + rad:ref_pos[0] + rad + ref.shape[1]] = ref
    inter = cv2.matchTemplate(a, m.astype(np.float32), cv2.TM_CCORR)  # inter[y, x]: m's top-left at (x - rad, y - rad)
    na, nm = float(ref.sum()), float(m.sum())
    best = (-1.0, 0, pos)
    for dy in (range(-rad, rad + 1) if xy else [0]):
        y = pos[1] + dy + rad
        if not 0 <= y < inter.shape[0]:
            continue
        for dx in range(-rad, rad + 1):
            x = pos[0] + dx + rad
            if not 0 <= x < inter.shape[1]:
                continue
            v = float(inter[y, x]); iou = v / (na + nm - v)
            d = abs(dx) + abs(dy)
            if iou > best[0] + 1e-6 or (abs(iou - best[0]) < 1e-6 and d < best[1]):
                best = (iou, d, (pos[0] + dx, pos[1] + dy))
    return best[2]


def parse_pick(spec: str) -> list[tuple[str, list[tuple[int, bool]]]]:
    anims = []
    for part in filter(None, (p.strip() for p in spec.split(";"))):
        name, idx = part.split(":")
        frames = []
        for tok in idx.split(","):
            flip = tok.endswith("f")
            tok = tok.rstrip("f")
            if "-" in tok:
                a, b = map(int, tok.split("-"))
                frames += [(i, flip) for i in range(a, b + 1)]
            else:
                frames.append((int(tok), flip))
        anims.append((name, frames))
    return anims


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("--index")
    ap.add_argument("--out")
    ap.add_argument("--pick")
    ap.add_argument("--scale", type=float, default=3.0)
    ap.add_argument("--cell")
    ap.add_argument("--min-h", type=int, default=90)
    ap.add_argument("--grid", help="C,R: one sprite per grid cell")
    ap.add_argument("--despeckle", type=int, default=0, help="drop alpha islands smaller than N px")
    ap.add_argument("--isolate", action="store_true", help="blank other sprites' pixels inside each box")
    ap.add_argument("--tight", action="store_true", help="save each pick cropped tightly, named <anim>.png")
    ap.add_argument("--register", choices=["x", "xy", "feet"], help="align each frame's body core to the anim's first frame")
    args = ap.parse_args()

    rgba = key_green(Image.open(args.sheet))
    if args.grid:
        sprites = grid_sprites(rgba, *map(int, args.grid.split(",")))
    else:
        sprites = find_sprites(rgba, args.min_h)
    print(f"{len(sprites)} sprites")

    if args.index:
        img = Image.fromarray(rgba)
        bg = Image.new("RGBA", img.size, (60, 56, 50, 255))
        bg.alpha_composite(img)
        d = ImageDraw.Draw(bg)
        for i, (x0, y0, x1, y1) in enumerate(sprites):
            d.rectangle((x0, y0, x1, y1), outline=(255, 0, 255), width=2)
            d.rectangle((x0, y0, x0 + 44, y0 + 30), fill=(0, 0, 0))
            d.text((x0 + 4, y0 + 2), str(i), fill=(255, 255, 0), font_size=26)
        bg.convert("RGB").save(args.index)
        return

    anims = parse_pick(args.pick)
    used = [sprites[i] for _, fr in anims for i, _ in fr]
    s = args.scale
    if args.cell:
        cw, ch = map(int, args.cell.split(","))
    else:
        cw = int(max(b[2] - b[0] for b in used) / s) + 4
        ch = int(max(b[3] - b[1] for b in used) / s) + 4
    os.makedirs(args.out, exist_ok=True)
    masks = sprite_masks(rgba, sprites, tuple(map(int, args.grid.split(","))) if args.grid else None) if args.isolate else None
    for name, frames in anims:
        for k, (i, flip) in enumerate(frames):
            x0, y0, x1, y1 = sprites[i]
            crop = rgba[y0:y1, x0:x1].copy()
            if masks is not None:
                crop[..., 3] = np.where(masks[i], crop[..., 3], 0)
            spr = Image.fromarray(crop)
            w, h = max(1, round((x1 - x0) / s)), max(1, round((y1 - y0) / s))
            spr = spr.resize((w, h), Image.BOX)
            # Harden alpha so edges stay crisp pixel-art style.
            al = spr.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
            if args.despeckle:
                m = (np.asarray(al) > 0).astype(np.uint8)
                n, lab, st, _ = cv2.connectedComponentsWithStats(m, 8)
                small = [j for j in range(1, n) if st[j, cv2.CC_STAT_AREA] < args.despeckle]
                if small:
                    al = Image.fromarray(np.where(np.isin(lab, small), 0, np.asarray(al)).astype(np.uint8))
            spr.putalpha(al)
            if flip:
                spr = spr.transpose(Image.FLIP_LEFT_RIGHT)
            if args.tight:
                spr.save(os.path.join(args.out, f"{name}.png" if len(frames) == 1 else f"{name}_{k}.png"))
                continue
            cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            pos = ((cw - w) // 2, ch - 2 - h)
            if args.register:
                if args.register == "feet":
                    m = cv2.erode(body_mask(np.asarray(spr), True).astype(np.uint8), np.ones((3, 3), np.uint8))
                    rows = np.nonzero(m.any(1))[0]
                    if len(rows):
                        pos = (pos[0], ch - 2 - (rows.max() + 2))
                core = body_core(np.asarray(spr))
                if k == 0:
                    ref_core, ref_pos = core, pos
                else:
                    pos = register(ref_core, ref_pos, core, pos, args.register == "xy", max(cw, ch) // 4)
            cell.paste(spr, pos, spr)
            cell.save(os.path.join(args.out, f"{name}_{k}.png"))
    print(f"cell {cw}x{ch}, wrote {sum(len(f) for _, f in anims)} frames to {args.out}")


if __name__ == "__main__":
    main()
