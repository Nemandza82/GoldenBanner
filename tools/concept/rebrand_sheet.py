"""Rebrand the original concept sheet: replace only the text, keep all original pixels elsewhere.

Usage: python tools/concept/rebrand_sheet.py <original.png> <title.png> <out.png>
  e.g. python tools/concept/rebrand_sheet.py "concept/Fearbane Concept Eng.png" \n       tools/concept/title-golden-banner.png concept/golden-banner-sheet.png

Text items are grouped by style. For each style group the script finds the font size and
letter spacing whose rendering best matches the original text (template matching, also on
unchanged reference labels of the same style), then for every item it locates the old text,
erases it with inpainting and draws the new string at the same baseline in the sampled color.
The big title block is transplanted from title.png, a crop of an AI-rebranded sheet
(1264 px wide, crop box TITLE_SRC); its lettering beats a stock font.
Output is lossless PNG.
"""
import sys
from pathlib import Path
from statistics import median

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = Path(__file__).resolve().parent.parent / "art" / "fonts"
REG = str(FONTS / "Alegreya.ttf")
ITA = str(FONTS / "Alegreya-Italic.ttf")

# Mixed-case groups keep natural letter spacing (tracking 0); caps groups get fitted tracking.
TRACK0 = {"obj", "card", "feat", "quote", "roster"}
WEIGHT = 500  # Alegreya variable weight; the original lettering is slightly heavier than Regular.
SS = 4  # supersampling factor for text rendering

# Map labels sit on busy terrain where matching is unreliable: fixed (size, tracking).
OVERRIDE = {"map": (15.6, 0.3)}

# group -> (font, unchanged reference labels of the same style: (box, text))
GROUPS = {
    # Panel headers differ in size per panel, so each changed header is its own style.
    "hdr_ue": (REG, []),
    "hdr_cp": (REG, []),
    "hdr_wm": (REG, [((620, 603, 795, 628), "GAMEPLAY FEATURES")]),
    "hdr_s": (REG, [((970, 38, 1045, 57), "OBJECTIVE")]),
    "obj": (REG, []),
    "unit": (REG, [((1436, 203, 1484, 219), "KNIGHT"), ((1148, 348, 1206, 362), "FORTRESS")]),
    "card": (REG, []),
    "feat": (REG, []),
    "quote": (ITA, []),
    "tab": (REG, [((1436, 641, 1490, 663), "CODEX")]),
    "roster": (REG, [((1129, 843, 1170, 861), "Knight")]),
    "stat": (REG, [((1439, 707, 1470, 726), "STR"), ((1439, 728, 1470, 747), "DEX"),
                   ((1439, 921, 1472, 938), "RNG")]),
    "map": (REG, [((506, 756, 594, 777), "RIVERFORD"), ((140, 800, 250, 821), "STONEBRIDGE"),
                  ((236, 932, 338, 952), "BLACKWOOD")]),
    "sub": (REG, []),
}

# (group, approx box around old text, old text, new text, align)
ITEMS = [
    ("hdr_s", (478, 29, 580, 48), "TURN ORDER", "HEROES IN THE FIELD", "left"),
    ("obj", (972, 63, 1110, 83), "Defeat the enemy leader", "Destroy all monster lairs", "left"),
    ("obj", (972, 86, 1095, 105), "Turns remaining: 12", "Lairs remaining: 3", "left"),
    ("hdr_ue", (1135, 30, 1285, 52), "UNIT EXAMPLES", "HERO CLASSES", "left"),
    ("unit", (1145, 203, 1203, 219), "FOOTMAN", "WARRIOR", "center"),
    ("unit", (1236, 203, 1283, 219), "ARCHER", "RANGER", "center"),
    ("unit", (1330, 203, 1385, 219), "CAVALRY", "OUTRIDER", "center"),
    ("hdr_cp", (28, 444, 212, 465), "CHARACTER PORTRAITS", "HERO PORTRAITS", "left"),
    ("card", (423, 472, 462, 491), "Lord", "Warrior", "left"),
    ("hdr_wm", (278, 602, 382, 625), "WORLD MAP", "WORLD MAP - CHOOSE A REALM", "left"),
    ("feat", (652, 644, 826, 669), "Turn-based tactical combat", "Build your town & hero guilds", "left"),
    ("feat", (652, 681, 826, 706), "Hero progression & skills", "Place bounties, heroes decide", "left"),
    ("feat", (652, 718, 826, 743), "Recruit units & manage party", "Heroes with greed & courage", "left"),
    ("feat", (652, 755, 826, 780), "Story-driven quests", "Defend against monster lairs", "left"),
    ("feat", (652, 792, 826, 817), "Explore historical locations", "Heroes spend gold in town", "left"),
    ("feat", (652, 828, 826, 850), "Meaningful choices", "Unlock realms on the", "left"),
    ("feat", (652, 850, 826, 872), "and consequences", "world map in any order", "left"),
    ("quote", (838, 856, 1020, 884), "„Some men are not", "„Every hero has", "center"),
    ("quote", (838, 884, 1020, 912), "born to be forgotten.”", "a price.”", "center"),
    ("tab", (1080, 641, 1150, 663), "PARTY", "HEROES", "center"),
    ("tab", (1168, 641, 1260, 663), "INVENTORY", "KINGDOM", "center"),
    ("tab", (1272, 641, 1333, 663), "SKILLS", "GUILDS", "center"),
    ("tab", (1348, 641, 1416, 663), "QUESTS", "BOUNTIES", "center"),
    ("roster", (1130, 698, 1162, 716), "Lord", "Warrior", "left"),
    ("roster", (1130, 771, 1182, 789), "Veteran", "Ranger", "left"),
    ("roster", (1130, 916, 1172, 934), "Seer", "Priestess", "left"),
    ("stat", (1439, 793, 1472, 811), "WIS", "GRD", "left"),
    ("stat", (1439, 815, 1472, 832), "CHA", "CRG", "left"),
    ("stat", (1439, 899, 1476, 917), "MOV", "SPD", "left"),
]

# Map labels sit on busy terrain: style comes from clean labels, center is given explicitly.
MAP_LABELS = [((306, 693, 411, 714), "NORTHWATCH", "WOLFVALE", (358, 703)),
              ((472, 674, 560, 696), "RAVENDALE", "WHITBURG", (516, 685))]
# Red subtitle under the big portrait: (erase box incl. arrow ornaments, text box, old, new).
SUBTITLE = ((50, 729, 242, 754), (92, 731, 186, 751), "FEARBANE", "GUILD CAPTAIN")
# Title block: erase box in the original; title.png was cropped at TITLE_SRC from a sheet
# AI_WIDTH px wide, which sets its scale and position on the original.
TITLE_ERASE = (135, 22, 466, 182)
TITLE_SRC = (100, 28, 382, 150)
AI_WIDTH = 1264


def ink_mask(rgb: np.ndarray, box, thr: float = 45.0) -> np.ndarray:
    """Pixels in box that are clearly brighter than the box's median (background) color."""
    x0, y0, x1, y1 = box
    region = rgb[y0:y1, x0:x1].astype(np.float32)
    bg = np.median(region.reshape(-1, 3), axis=0)
    dist = np.linalg.norm(region - bg, axis=2)
    return (dist > thr) & (region.mean(axis=2) > bg.mean())


def text_color(rgb: np.ndarray, box) -> tuple[int, int, int]:
    x0, y0, x1, y1 = box
    px = rgb[y0:y1, x0:x1][ink_mask(rgb, box)].astype(np.float32)
    lum = px.mean(axis=1)
    return tuple(int(v) for v in np.median(px[lum >= np.percentile(lum, 70)], axis=0))


def make_font(path: str, size: float):
    f = ImageFont.truetype(path, size * SS)
    f.set_variation_by_axes([WEIGHT])
    return f


def rasterize(text: str, path: str, size: float, tracking: float, fx: float = 0.0, fy: float = 0.0):
    """Antialiased text ink at 1x via SSx supersampling.
    Returns (alpha, left, top, right): alpha's top-left sits at (origin_int + left, origin_int + top),
    where the text baseline origin is origin_int + (fx, fy) with 0 <= fx, fy < 1."""
    font = make_font(path, size)
    m = int(size) + 4
    w, h = int(len(text) * size * 1.4) + 2 * m, int(size * 3) + 2
    by = int(size * 2)
    img = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(img)
    x, y = (m + fx) * SS, (by + fy) * SS
    for ch in text:
        d.text((x, y), ch, font=font, fill=255, anchor="ls")
        x += font.getlength(ch) + tracking * SS
    img = img.reduce(SS)
    l, t, r, b = img.getbbox()
    return np.asarray(img.crop((l, t, r, b))).astype(np.float32), l - m, t - by, r - m


def locate(rgb: np.ndarray, box, text: str, style):
    """Best match of rendered text inside box: (score, baseline origin x, y)."""
    path, size, tracking = style[:3]
    pad = 4
    x0, y0 = box[0] - pad, box[1] - pad
    region = rgb[y0:box[3] + pad, x0:box[2] + pad].astype(np.float32).mean(axis=2)
    a, al, at, _ = rasterize(text, path, size, tracking)
    if a.shape[0] >= region.shape[0] or a.shape[1] >= region.shape[1]:
        return -1.0, 0, 0
    res = cv2.matchTemplate(region, a, cv2.TM_CCOEFF_NORMED)
    _, score, _, loc = cv2.minMaxLoc(res)
    return score, x0 + loc[0] - al, y0 + loc[1] - at


def fit_one(rgb: np.ndarray, box, text: str, path: str, track0: bool):
    """Font size and tracking that best reproduce one piece of old text."""
    ys, xs = np.nonzero(ink_mask(rgb, box))
    ink_w, ink_h = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
    n = max(1, len(text) - 1)
    best = (-2.0, 0.0, 0.0)
    for tenth in range(max(60, int(ink_h * 9)), min(400, int(ink_h * 24)), 3):
        size = tenth / 10
        if track0:
            trs = [0.0]
        else:
            t0 = (ink_w - rasterize(text, path, size, 0)[0].shape[1]) / n
            trs = [max(-0.5, min(5.0, t0 + dt)) for dt in (-0.4, 0.0, 0.4)]
        for tr in trs:
            score = locate(rgb, box, text, (path, size, tr))[0]
            if score > best[0]:
                best = (score, size, tr)
    return best


def fit_groups(rgb: np.ndarray) -> dict:
    samples: dict[str, list] = {g: [(b, t) for b, t in refs] for g, (_, refs) in GROUPS.items()}
    for g, box, old, _, _ in ITEMS:
        samples[g].append((box, old))
    samples["sub"].append((SUBTITLE[1], SUBTITLE[2]))
    styles = {}
    for g, items in samples.items():
        path = GROUPS[g][0]
        fits = [fit_one(rgb, b, t, path, g in TRACK0) for b, t in items]
        size = median(f[1] for f in fits)
        tracking = median(f[2] for f in fits)
        if g in OVERRIDE:
            size, tracking = OVERRIDE[g]
        colors = np.array([text_color(rgb, b) for b, _ in items])
        color = tuple(int(v) for v in np.median(colors, axis=0))
        styles[g] = (path, size, tracking, color)
        print(f"style {g:7} size {size:5.1f} track {tracking:+.2f} color {color} "
              f"(from {len(fits)}: {', '.join(f'{f[1]:.1f}' for f in fits)})")
    return styles


def erase(rgb: np.ndarray, mask_full: np.ndarray, grow: int = 2) -> np.ndarray:
    k = np.ones((2 * grow + 1, 2 * grow + 1), np.uint8)
    m = cv2.dilate(mask_full.astype(np.uint8) * 255, k)
    return cv2.inpaint(rgb, m, 4, cv2.INPAINT_TELEA)


def box_mask(shape, box, mask) -> np.ndarray:
    full = np.zeros(shape[:2], bool)
    full[box[1]:box[3], box[0]:box[2]] = mask
    return full


def draw_text(rgb: np.ndarray, origin, text: str, style) -> np.ndarray:
    path, size, tracking, color = style
    ix, iy = int(np.floor(origin[0])), int(np.floor(origin[1]))
    a, l, t, _ = rasterize(text, path, size, tracking, origin[0] - ix, origin[1] - iy)
    a = (a / 255)[..., None]
    y0, x0 = iy + t, ix + l
    dst = rgb[y0:y0 + a.shape[0], x0:x0 + a.shape[1]].astype(np.float32)
    rgb = rgb.copy()
    rgb[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = (dst * (1 - a) + np.array(color) * a).astype(np.uint8)
    return rgb


def text_span(text: str, style) -> tuple[float, float]:
    _, l, _, r = rasterize(text, *style[:3])
    return l, r


def replace(rgb, box, old, new, align, style, erase_box=None):
    _, _, oy = locate(rgb, box, old, style)
    ys, xs = np.nonzero(ink_mask(rgb, box))
    ink_l, ink_r = box[0] + xs.min(), box[0] + xs.max() + 1
    nl, nr = text_span(new, style)
    eb = erase_box or box
    rgb = erase(rgb, box_mask(rgb.shape, eb, ink_mask(rgb, eb, thr=30 if erase_box else 45)))
    if align == "left":
        x = ink_l - nl
    elif align == "right":
        x = ink_r - nr
    else:
        x = (ink_l + ink_r) / 2 - (nl + nr) / 2
    print(f"  {old!r:30} -> {new!r}")
    return draw_text(rgb, (x, oy), new, style), (x + nl, x + nr)


def transplant_title(rgb: np.ndarray, title: Image.Image) -> np.ndarray:
    m = ink_mask(rgb, TITLE_ERASE, thr=18)
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)) > 0
    rgb = erase(rgb, box_mask(rgb.shape, TITLE_ERASE, m), grow=3)

    scale = rgb.shape[1] / AI_WIDTH
    src = title
    src = src.resize((round(src.width * scale), round(src.height * scale)), Image.LANCZOS)
    s = np.asarray(src).astype(np.float32)
    bg = np.median(s.reshape(-1, 3), axis=0)
    alpha = np.clip((s.mean(axis=2) - bg.mean() - 10) / 45, 0, 1)[..., None]
    dx, dy = round(TITLE_SRC[0] * scale), round(TITLE_SRC[1] * scale)
    dst = rgb[dy:dy + s.shape[0], dx:dx + s.shape[1]].astype(np.float32)
    rgb[dy:dy + s.shape[0], dx:dx + s.shape[1]] = (dst * (1 - alpha) + s * alpha).astype(np.uint8)
    return rgb


def main() -> None:
    original, title_path, out = sys.argv[1:4]
    rgb = np.array(Image.open(original).convert("RGB"))
    styles = fit_groups(rgb)

    rgb = transplant_title(rgb, Image.open(title_path).convert("RGB"))
    for g, box, old, new, align in ITEMS:
        rgb, _ = replace(rgb, box, old, new, align, styles[g])

    style = styles["map"]
    for box, old, new, (cx, cy) in MAP_LABELS:
        rgb = erase(rgb, box_mask(rgb.shape, box, ink_mask(rgb, box, thr=30)))
        a, nl, nt, nr = rasterize(new, *style[:3])
        rgb = draw_text(rgb, (cx - (nl + nr) / 2, cy - nt - a.shape[0] / 2), new, style)
        print(f"  {old!r:30} -> {new!r}")

    erase_box, text_box, old, new = SUBTITLE
    color = styles["sub"][3]
    rgb, (tl, tr) = replace(rgb, text_box, old, new, "center", styles["sub"], erase_box)
    img = Image.fromarray(rgb)
    d = ImageDraw.Draw(img)
    cy = (text_box[1] + text_box[3]) // 2 + 1
    d.line([(tl - 22, cy), (tl - 7, cy)], fill=color, width=1)
    d.line([(tr + 7, cy), (tr + 22, cy)], fill=color, width=1)
    img.save(out, optimize=True)
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
