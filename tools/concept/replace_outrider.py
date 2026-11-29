"""Replace the cut Outrider hero class with the Rogue in two concept sheets.

Usage: python tools/concept/replace_outrider.py [--debug DIR]

Inputs are always the pristine copies in concept/_originals/ (created from the current
concept files on the first run), so the script is deterministic and re-runnable.
  1) concept/Fearbane Hero Units II.png: the OUTRIDER / SCOUT column becomes ROGUE
     (portrait, banner, title, icon lines, action sprites, 4-direction sprites), all art taken
     from concept/Fearbane Hero Units Rogue.png; frame, plate and other columns stay original.
  2) concept/golden-banner-sheet.png: the OUTRIDER unit in HERO CLASSES becomes ROGUE.
Text is re-drawn with the font/size/tracking/color fitted to the old text by template matching
(helpers from rebrand_sheet.py); erased sprite areas are refilled with background texture
copied tile-by-tile from clean parts of the same panel. No AI calls. Output is lossless PNG.
"""
import shutil
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rebrand_sheet as rb  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CONCEPT = ROOT / "concept"
ORIG = CONCEPT / "_originals"
HERO2 = "Fearbane Hero Units II.png"
ROGUE = "Fearbane Hero Units Rogue.png"
GB = "golden-banner-sheet.png"


def original(name: str) -> np.ndarray:
    ORIG.mkdir(exist_ok=True)
    backup = ORIG / name
    if not backup.exists():
        shutil.copy2(CONCEPT / name, backup)
    return np.array(Image.open(backup).convert("RGB"))


# ---------------------------------------------------------------- generic helpers

def lum(rgb: np.ndarray) -> np.ndarray:
    return rgb.astype(np.float32).mean(axis=2)


def fill_holes(m: np.ndarray) -> np.ndarray:
    m = m.astype(np.uint8)
    h, w = m.shape
    ff = np.pad(m, 1).copy()
    cv2.floodFill(ff, np.zeros((h + 4, w + 4), np.uint8), (0, 0), 2)
    return (ff[1:-1, 1:-1] != 2)


def lowfreq(rgb: np.ndarray, clean: np.ndarray, sigma: float = 14) -> np.ndarray:
    """Smooth background estimate that ignores non-clean pixels (normalized convolution)."""
    w = cv2.GaussianBlur(clean.astype(np.float32), (0, 0), sigma)[..., None]
    v = cv2.GaussianBlur(rgb.astype(np.float32) * clean[..., None], (0, 0), sigma)
    return v / np.maximum(w, 1e-4)


def texture_fill(rgb: np.ndarray, fill: np.ndarray, clean: np.ndarray, seed: int, tile: int = 7) -> np.ndarray:
    """Refill `fill` pixels with background texture: random clean tiles of the same image,
    high-pass copied onto the low-frequency background estimate of the target spot."""
    rng = np.random.default_rng(seed)
    out = rgb.astype(np.float32).copy()
    lf = lowfreq(rgb, clean)
    hf = rgb.astype(np.float32) - lf
    ok = cv2.erode(clean.astype(np.uint8), np.ones((tile, tile), np.uint8), anchor=(0, 0),
                   borderType=cv2.BORDER_CONSTANT, borderValue=0)
    cy, cx = np.nonzero(ok)
    ys, xs = np.nonzero(fill)
    for ty in range(ys.min(), ys.max() + 1, tile):
        for tx in range(xs.min(), xs.max() + 1, tile):
            f = fill[ty:ty + tile, tx:tx + tile]
            if not f.any():
                continue
            # prefer donor tiles near the target so slow shading stays local
            near = (np.abs(cy - ty) < 120) & (np.abs(cx - tx) < 120)
            idx = np.nonzero(near)[0] if near.sum() > 20 else np.arange(len(cy))
            k = idx[rng.integers(len(idx))]
            sy, sx = cy[k], cx[k]
            h, w = f.shape
            patch = lf[ty:ty + h, tx:tx + w] + hf[sy:sy + h, sx:sx + w]
            out[ty:ty + h, tx:tx + w][f] = patch[f]
    return np.clip(out, 0, 255).astype(np.uint8)


def cutout(src: np.ndarray, box, thr: float = 14.0, keep_largest: bool = False):
    """Sprite + alpha from a dark-background sheet. Returns (rgb, alpha[0..1]) tight-cropped."""
    x0, y0, x1, y1 = box
    reg = src[y0:y1, x0:x1].astype(np.float32)
    bg = np.median(np.concatenate([reg[:3].reshape(-1, 3), reg[-3:].reshape(-1, 3),
                                   reg[:, :3].reshape(-1, 3), reg[:, -3:].reshape(-1, 3)]), axis=0)
    d = np.linalg.norm(reg - bg, axis=2)
    m = (d > thr).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m)
    keep = np.zeros_like(m, bool)
    big = max(stats[1:, cv2.CC_STAT_AREA]) if n > 1 else 0
    for i in range(1, n):
        a = stats[i, cv2.CC_STAT_AREA]
        if (keep_largest and a == big) or (not keep_largest and a >= 30):
            keep |= lab == i
    keep = fill_holes(keep)
    soft = np.clip((d - thr * 0.4) / (thr * 0.6), 0, 1)
    edge = cv2.dilate(keep.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    alpha = np.where(keep, 1.0, np.where(edge, soft, 0.0)).astype(np.float32)
    ys, xs = np.nonzero(alpha > 0.05)
    t, b, l, r = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    return reg[t:b, l:r], alpha[t:b, l:r]


def scale(rgb: np.ndarray, alpha: np.ndarray, s: float):
    w, h = max(1, round(rgb.shape[1] * s)), max(1, round(rgb.shape[0] * s))
    pm = cv2.resize(rgb * alpha[..., None], (w, h), interpolation=cv2.INTER_AREA)
    a = cv2.resize(alpha, (w, h), interpolation=cv2.INTER_AREA)
    col = pm / np.maximum(a[..., None], 1e-4)
    # mild re-sharpen so the downscaled pixel art keeps its crispness
    blur = cv2.GaussianBlur(col, (0, 0), 0.8)
    col = np.clip(col + 0.35 * (col - blur), 0, 255)
    return col, a


def paste(dst: np.ndarray, rgb: np.ndarray, alpha: np.ndarray, x: int, y: int) -> np.ndarray:
    """Alpha-blend sprite with its top-left at (x, y)."""
    h, w = alpha.shape
    reg = dst[y:y + h, x:x + w].astype(np.float32)
    a = alpha[..., None]
    dst[y:y + h, x:x + w] = np.clip(reg * (1 - a) + rgb * a, 0, 255).astype(np.uint8)
    return dst


def place_feet(dst, spr, cx: float, feet_y: int):
    rgb, a = spr
    return paste(dst, rgb, a, round(cx - a.shape[1] / 2), feet_y - a.shape[0])


def object_mask(rgb: np.ndarray, box, thr: float = 30.0, grow: int = 3) -> np.ndarray:
    """Everything in box that stands out from the dark panel background (full-size mask)."""
    x0, y0, x1, y1 = box
    reg = rgb[y0:y1, x0:x1].astype(np.float32)
    bg = np.median(reg.reshape(-1, 3), axis=0)
    m = (np.linalg.norm(reg - bg, axis=2) > thr).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
    m = fill_holes(m).astype(np.uint8)
    m = cv2.dilate(m, np.ones((2 * grow + 1, 2 * grow + 1), np.uint8)) > 0
    full = np.zeros(rgb.shape[:2], bool)
    full[y0:y1, x0:x1] = m
    return full


def rect(shape, box) -> np.ndarray:
    m = np.zeros(shape[:2], bool)
    m[box[1]:box[3], box[0]:box[2]] = True
    return m


def ink_cols(rgb, box):
    m = rb.ink_mask(rgb, box)
    return np.nonzero(m.any(axis=0))[0] + box[0]


def recolor_like(icon_rgb, icon_a, ref_rgb, ref_a):
    """Palette transfer by luminance rank: the new icon takes the reference icon's colors."""
    ref = ref_rgb[ref_a > 0.6].reshape(-1, 3)
    ref = ref[np.argsort(ref.mean(axis=1))]
    l = icon_rgb.mean(axis=2)
    sel = icon_a > 0.05
    ranks = np.zeros_like(l)
    order = np.argsort(l[sel])
    r = np.empty(len(order))
    r[order] = np.linspace(0, 1, len(order))
    ranks[sel] = r
    idx = np.clip((ranks * (len(ref) - 1)).astype(int), 0, len(ref) - 1)
    return ref[idx].astype(np.float32)


# ---------------------------------------------------------------- 1) Hero Units II column

COL = (401, 755)            # inner x range of the 2nd column panel
PORTRAIT_Y = (141, 468)     # replaced portrait rows (plate and frame ornaments restored on top)
PLATE = [(423, 459), (446, 435), (719, 435), (741, 459), (719, 482), (446, 482)]
CORNERS = [(401, 141, 430, 165), (721, 141, 755, 165)]
PLATE_SIDES = [(401, 438, 428, 480), (736, 438, 755, 480)]
# rogue sheet: portrait crop (x0, y0, x1) scaled to the column width; its own frame corner
# ornament near the banner is inpainted away first
R_PORTRAIT = (118, 135, 688)
R_CORNER = (650, 126, 700, 158)

TITLE_BOX = (455, 441, 722, 474)          # "OUTRIDER / SCOUT"
TITLE_REF = [((864, 441, 1050, 474), "BERSERKER"), ((86, 441, 330, 474), "MAGE / WIZARD")]
L1 = {"left": (481, 494, 538, 524), "right": (567, 494, 680, 524), "bullet": (543, 500, 563, 518)}
L2_BOX = (481, 538, 745, 570)             # "Fast, scouts ahead, retreats first"
L2_REF = [((95, 538, 365, 570), "Fragile, greedy for rare rewards")]
ICON1 = (424, 488, 472, 530)
ICON2 = (420, 536, 474, 570)
SPRITES_A = (401, 585, 755, 794)          # action sprites (above the separator at y 795-796)
SPRITES_B = (401, 799, 755, 961)          # 4-direction row

# rogue sheet sprite boxes (generous; tightened by cutout)
R_BIG = (712, 410, 955, 703)
R_RUN = [(985, 435, 1092, 534), (1110, 435, 1218, 534), (1245, 435, 1350, 534)]
R_ATK = [(972, 572, 1100, 684), (1110, 560, 1320, 684)]
R_DIR = [(760, 722, 905, 945), (938, 722, 1072, 945), (1112, 722, 1252, 945), (1295, 722, 1435, 945)]
R_ICON_DAGGERS = (758, 220, 836, 290)
R_ICON_RUN = (755, 308, 832, 380)


def rogue_portrait(rsrc: np.ndarray, w: int, h: int) -> np.ndarray:
    src = rsrc.copy()
    x0, y0, x1, y1 = R_CORNER
    reg = src[y0:y1, x0:x1].astype(np.float32)
    gold = (reg[..., 0] > 110) & (reg[..., 0] > reg[..., 2] * 1.6)
    # keep the banner pole cap (lower part of the box, right end of the pole)
    gold[18:, :] = False
    m = np.zeros(src.shape[:2], np.uint8)
    m[y0:y1, x0:x1] = cv2.dilate(gold.astype(np.uint8), np.ones((3, 3), np.uint8))
    src = cv2.inpaint(src, m * 255, 3, cv2.INPAINT_TELEA)
    sx0, sy0, sx1 = R_PORTRAIT
    s = w / (sx1 - sx0)
    sh = round(h / s)
    crop = src[sy0:sy0 + sh, sx0:sx1]
    return cv2.resize(crop, (w, h), interpolation=cv2.INTER_AREA)


def ornament_alpha(rgb, box, lthr: float = 95) -> np.ndarray:
    x0, y0, x1, y1 = box
    reg = rgb[y0:y1, x0:x1].astype(np.float32)
    l = reg.mean(axis=2)
    m = (l > lthr) & (reg[..., 0] > reg[..., 2] * 1.5)
    a = cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
    return np.maximum(m.astype(np.float32), cv2.GaussianBlur(a, (3, 3), 0) * 0.85)


def fit_style(rgb, items, path, track0):
    from statistics import median
    fits = [rb.fit_one(rgb, b, t, path, track0) for b, t in items]
    size = median(f[1] for f in fits)
    tr = median(f[2] for f in fits)
    color = tuple(int(v) for v in np.median([rb.text_color(rgb, b) for b, _ in items], axis=0))
    print(f"  fit {[t for _, t in items]}: size {size:.1f} track {tr:+.2f} color {color} "
          f"scores {[round(f[0], 3) for f in fits]}")
    return (path, size, tr, color)


def hero_units(dbg: Path | None) -> np.ndarray:
    rgb = original(HERO2)
    rsrc = original(ROGUE)
    orig = rgb.copy()
    print("Hero Units II:")

    # --- portrait
    y0, y1 = PORTRAIT_Y
    x0, x1 = COL
    port = rogue_portrait(rsrc, x1 - x0, y1 - y0).astype(np.float32)
    fade = np.ones(y1 - y0, np.float32)
    fade[-12:] = np.linspace(1, 0, 12)
    under = rgb[y0:y1, x0:x1].astype(np.float32)
    # below the plate's side ornaments the original portrait still shows: refill with panel bg
    side = np.zeros(rgb.shape[:2], bool)
    side[455:y1 + 4, x0:x1] = True
    side &= ~cv2.fillPoly(np.zeros(rgb.shape[:2], np.uint8), [np.array(PLATE)], 1).astype(bool)
    clean = rect(rgb.shape, (x0, 484, x1, 492)) | rect(rgb.shape, (x0, 572, x1, 580))
    filled = texture_fill(rgb, side, clean, seed=1)
    under = filled[y0:y1, x0:x1].astype(np.float32)
    a = fade[:, None, None]
    rgb[y0:y1, x0:x1] = np.clip(port * a + under * (1 - a), 0, 255).astype(np.uint8)
    # restore frame corner ornaments and the plate (with its side ornaments)
    for box in CORNERS + PLATE_SIDES:
        bx0, by0, bx1, by1 = box
        oa = ornament_alpha(orig, box)[..., None]
        reg = rgb[by0:by1, bx0:bx1].astype(np.float32)
        rgb[by0:by1, bx0:bx1] = (reg * (1 - oa) + orig[by0:by1, bx0:bx1] * oa).astype(np.uint8)
    pm = cv2.fillPoly(np.zeros(rgb.shape[:2], np.uint8), [np.array(PLATE)], 1).astype(bool)
    rgb[pm] = orig[pm]
    rgb[:y0, :] = orig[:y0, :]

    # --- title
    tstyle = fit_style(orig, [(TITLE_BOX, "OUTRIDER / SCOUT")] + TITLE_REF, rb.REG, False)
    _, _, oy = rb.locate(orig, TITLE_BOX, "OUTRIDER / SCOUT", tstyle)
    rgb = rb.erase(rgb, rb.box_mask(rgb.shape, TITLE_BOX, rb.ink_mask(orig, TITLE_BOX)))
    nl, nr = rb.text_span("ROGUE", tstyle)
    plate_cx = (PLATE[0][0] + PLATE[3][0]) / 2
    rgb = rb.draw_text(rgb, (plate_cx - (nl + nr) / 2, oy), "ROGUE", tstyle)

    # --- line 2
    lstyle = fit_style(orig, [(L2_BOX, "Fast, scouts ahead, retreats first")] + L2_REF, rb.ITA, True)
    _, _, oy2 = rb.locate(orig, L2_BOX, "Fast, scouts ahead, retreats first", lstyle)
    left = ink_cols(orig, L2_BOX)[0]
    rgb = rb.erase(rgb, rb.box_mask(rgb.shape, L2_BOX, rb.ink_mask(orig, L2_BOX)))
    new2 = "Greedy, flees when outnumbered"
    nl, _ = rb.text_span(new2, lstyle)
    rgb = rb.draw_text(rgb, (left - nl, oy2), new2, lstyle)

    # --- line 1: word • word, keeping the original bullet and its gaps
    _, _, oy1 = rb.locate(orig, L1["right"], "Exploration", lstyle)
    lcols, rcols, bcols = ink_cols(orig, L1["left"]), ink_cols(orig, L1["right"]), ink_cols(orig, L1["bullet"])
    gap1, gap2 = bcols[0] - lcols[-1] - 1, rcols[0] - bcols[-1] - 1
    bb = L1["bullet"]
    bm = rb.ink_mask(orig, bb)
    bys, bxs = np.nonzero(bm)
    bpatch = orig[bb[1]:bb[3], bb[0]:bb[2]].astype(np.float32)
    bg_l = np.median(bpatch.reshape(-1, 3), axis=0)
    balpha = np.clip((bpatch.mean(axis=2) - bg_l.mean()) / (rb.text_color(orig, L1["right"])[0] - bg_l.mean()), 0, 1)
    for box in (L1["left"], L1["right"], L1["bullet"]):
        rgb = rb.erase(rgb, rb.box_mask(rgb.shape, box, rb.ink_mask(orig, box)))
    w1, w2 = "Skirmisher", "Treasure Hunter"
    # the new line is longer than the old one: tighten the bullet gaps, then the tracking,
    # until it ends where the longest original line of the column ends
    limit = ink_cols(orig, L2_BOX)[-1] + 2
    bw = bxs.max() - bxs.min() + 1
    st = lstyle
    for k in range(12):
        g1, g2 = max(10, gap1 - k), max(9, gap2 - k)
        tr = -0.08 * max(0, k - 6)
        st = (lstyle[0], lstyle[1], tr, lstyle[3])
        l1, r1 = rb.text_span(w1, st)
        l2, r2 = rb.text_span(w2, st)
        end = lcols[0] + (r1 - l1) + g1 + bw + g2 + (r2 - l2)
        if end <= limit:
            break
    x = lcols[0] - l1
    rgb = rb.draw_text(rgb, (x, oy1), w1, st)
    bx = round(x + r1 + g1)
    bsub = balpha[bys.min():bys.max() + 1, bxs.min():bxs.max() + 1]
    bcolor = np.array(lstyle[3], np.float32)
    rgb = paste(rgb, np.broadcast_to(bcolor, bsub.shape + (3,)), bsub, bx, bb[1] + bys.min())
    rgb = rb.draw_text(rgb, (bx + bw + g2 - l2, oy1), w2, st)
    print(f"  line1 gaps {g1}/{g2} (orig {gap1}/{gap2}), tracking {tr:+.2f}, ends at {end:.0f} (limit {limit})")

    # --- icons: rogue icons recolored with the old icons' palette, same height and center
    for box, rbox in ((ICON1, R_ICON_DAGGERS), (ICON2, R_ICON_RUN)):
        om = object_mask(orig, box, thr=40, grow=1) & rect(rgb.shape, box)
        ys, xs = np.nonzero(om)
        ref_rgb, ref_a = cutout(orig, box, thr=40)
        clean = rect(rgb.shape, (box[0] - 20, box[1], box[2] + 6, box[3])) & ~om
        rgb = texture_fill(rgb, om, clean, seed=box[1], tile=4)
        ic, ia = cutout(rsrc, rbox, thr=40)
        h_old = ys.max() - ys.min() + 1
        h_new = min(h_old + 2, 33) if box is ICON1 else 30
        ic, ia = scale(ic, ia, h_new / ia.shape[0])
        ic = recolor_like(ic, ia, ref_rgb, ref_a)
        cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
        rgb = paste(rgb, ic, ia, round(cx - ia.shape[1] / 2), round(cy - ia.shape[0] / 2))

    # --- sprites: erase the outrider ones, refill with panel texture, place rogue sprites
    for box, seed in ((SPRITES_A, 11), (SPRITES_B, 12)):
        om = object_mask(orig, box, thr=22, grow=4) & rect(rgb.shape, box)
        clean = rect(rgb.shape, box) & ~om
        rgb = texture_fill(rgb, om, clean, seed=seed)
        if dbg:
            Image.fromarray((om * 255).astype(np.uint8)).save(dbg / f"mask_{seed}.png")

    big = scale(*cutout(rsrc, R_BIG, keep_largest=True), 0.62)
    rgb = place_feet(rgb, big, 406 + big[1].shape[1] / 2, 787)
    run = [scale(*cutout(rsrc, b, keep_largest=True), 0.6) for b in R_RUN]
    for spr, cx in zip(run, (592, 655, 718)):
        rgb = place_feet(rgb, spr, cx, 686)
    atk = [scale(*cutout(rsrc, b), 0.56) for b in R_ATK]
    rgb = place_feet(rgb, atk[0], 595, 787)
    rgb = place_feet(rgb, atk[1], 690, 787)
    dirs = [scale(*cutout(rsrc, b, keep_largest=True), 0.52) for b in R_DIR]
    for spr, cx in zip(dirs, (460, 540, 622, 705)):
        rgb = place_feet(rgb, spr, cx, 938)
    return rgb


# ---------------------------------------------------------------- 2) golden-banner-sheet

GB_SPRITE = (1296, 78, 1416, 202)          # mounted outrider (incl. shadow)
GB_LABEL = (1328, 203, 1388, 219)          # "OUTRIDER"
GB_REFS = [((1145, 203, 1203, 219), "WARRIOR"), ((1236, 203, 1283, 219), "RANGER"),
           ((1436, 203, 1484, 219), "KNIGHT")]
GB_WARRIOR = (1140, 95, 1210, 202)


def golden_banner() -> np.ndarray:
    rgb = original(GB)
    rsrc = original(ROGUE)
    orig = rgb.copy()
    print("golden-banner-sheet:")
    style = fit_style(orig, [(GB_LABEL, "OUTRIDER")] + GB_REFS, rb.REG, False)
    # labels are lit unevenly; take the brightest neighbour's color so ROGUE does not look dim
    bright = max((rb.text_color(orig, b) for b, _ in GB_REFS), key=sum)
    style = style[:3] + (bright,)
    _, _, oy = rb.locate(orig, GB_LABEL, "OUTRIDER", style)
    cols = ink_cols(orig, GB_LABEL)
    cx = (cols[0] + cols[-1] + 1) / 2

    om = object_mask(orig, GB_SPRITE, thr=20, grow=3) & rect(rgb.shape, GB_SPRITE)
    clean = rect(rgb.shape, (1130, 60, 1515, 225)) & ~object_mask(orig, (1130, 60, 1515, 225), thr=20, grow=4)
    rgb = texture_fill(rgb, om, clean, seed=21, tile=5)
    rgb = rb.erase(rgb, rb.box_mask(rgb.shape, GB_LABEL, rb.ink_mask(orig, GB_LABEL)))
    nl, nr = rb.text_span("ROGUE", style)
    rgb = rb.draw_text(rgb, (cx - (nl + nr) / 2, oy), "ROGUE", style)

    wm = object_mask(orig, GB_WARRIOR, thr=30, grow=0) & rect(rgb.shape, GB_WARRIOR)
    wy = np.nonzero(wm.any(axis=1))[0]
    feet = int(wy.max()) - 2
    spr = cutout(rsrc, R_DIR[0], keep_largest=True)
    h = wy.max() - wy.min() + 1 - 4
    spr = scale(*spr, h / spr[1].shape[0])
    # soft ground shadow like the neighbouring units have
    yy, xx = np.mgrid[0:rgb.shape[0], 0:rgb.shape[1]]
    sh = np.exp(-(((xx - cx) / 30.0) ** 2 + ((yy - feet + 1) / 5.0) ** 2)) * 0.45
    rgb = (rgb * (1 - sh[..., None])).astype(np.uint8)
    rgb = place_feet(rgb, spr, cx, feet)
    print(f"  rogue sprite height {spr[1].shape[0]}, feet y {feet}, center x {cx:.0f}")
    return rgb


def main() -> None:
    dbg = None
    if "--debug" in sys.argv:
        dbg = Path(sys.argv[sys.argv.index("--debug") + 1])
        dbg.mkdir(parents=True, exist_ok=True)
    out_dir = dbg if dbg else CONCEPT
    Image.fromarray(hero_units(dbg)).save(out_dir / HERO2, optimize=True)
    Image.fromarray(golden_banner()).save(out_dir / GB, optimize=True)
    print(f"wrote to {out_dir}")


if __name__ == "__main__":
    main()
