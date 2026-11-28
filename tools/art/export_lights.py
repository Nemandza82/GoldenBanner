"""Building lights: splits the painted lights of each building sprite (torch flames, candles,
lanterns, lit windows, forge) into an unlit base sprite, an emission layer and light points.
Everything is done by script on the ORIGINAL painted sprite (never by AI re-generation).

For assets/buildings/<name>.png writes (the original is never touched):
  <name>_base.png     the building "unlit": flames removed (inpainted from the surrounding wall),
                      lit windows turned into dark glass, the painted warm glow halo on walls and
                      ground divided out (back toward the local material color). Pixel-crisp, the
                      alpha channel is unchanged.
  <name>_emit.png     the light pixels only (original colors), drawn on top in game by
                      scripts/building_lights.gdshader (flames move, windows glow steadily).
  <name>_emitmap.png  per pixel data for that shader: R = light kind code (see KIND_CODE),
                      G = light index into <name>_lights.json, B = px above the flame bottom.
                      The flame zone is the flame grown 2 px up and 1 px sideways so tips can
                      flicker past the painted shape.
  <name>_lights.json  [{"pos": [x, y] (texture px from the top-left), "kind": torch|candle|
                      lantern|window|forge|den_torch, "radius": px (optional, preset default),
                      "energy": (optional), "color": [r, g, b] 0..1, "area": px}]

Manual overrides: an entry with "manual": true is kept on every export. It claims the detected
glow group whose center lies within MANUAL_SNAP px (kind/radius/energy/color from the entry). With
"off": true the claimed glow is left in the base art as it is and gets no light. A manual entry
with no glow nearby is a light without emission pixels (e.g. an extra light on the ground).

Runtime: scripts/building_lights.gd (BuildingLights.attach). Presets per kind live there.
Usage: python tools/art/export_lights.py [names...]   (default: every building)
Writes art/buildings-lights-preview.png: per building original | base | emission | masks
(red = flame, cyan = window, magenta = forge, yellow = lantern, green = halo strength) with the
light points."""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

DIR = Path('assets/buildings')
MANUAL_SNAP = 10.0
KIND_CODE = {'torch': 1, 'candle': 1, 'den_torch': 1, 'lantern': 2, 'window': 3, 'forge': 4}
FLAMES = {'torch', 'candle', 'den_torch'}
# Radius (px) of the painted glow halo around each light kind that is divided out of the base.
HALO_R = {'torch': 30, 'den_torch': 30, 'candle': 12, 'lantern': 14, 'window': 8, 'forge': 44}
PREVIEW_COL = {'torch': (255, 60, 0), 'den_torch': (255, 120, 0), 'candle': (255, 200, 0),
               'lantern': (255, 240, 60), 'window': (0, 200, 255), 'forge': (255, 0, 255)}


def light_core(rgba: np.ndarray) -> np.ndarray:
    """Pixels that ARE a light: fire, lamp flame, lit glass (saturated warm and bright, or hot)."""
    rgb = np.ascontiguousarray(rgba[..., :3])
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV).astype(np.int32)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    warm = (h >= 4) & (h <= 32) & (s >= 205) & (v >= 120)
    hot = (h >= 8) & (h <= 40) & (v >= 220) & (s >= 60)
    m = (warm | hot) & (rgba[..., 3] > 0)
    n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
    keep = np.zeros_like(m)
    for i in range(1, n):
        part = lab == i
        # a real light has a bright center; lone sunlit wood pixels do not
        if st[i, 4] >= 3 and v[part].max() >= 185:
            keep |= part
    return keep


def groups(core: np.ndarray) -> list[np.ndarray]:
    grown = cv2.dilate(core.astype(np.uint8), np.ones((5, 5), np.uint8))
    n, lab = cv2.connectedComponents(grown, connectivity=8)
    return [core & (lab == i) for i in range(1, n) if (core & (lab == i)).sum() >= 3]


def auto_kind(name: str, rgba: np.ndarray, part: np.ndarray) -> str:
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)
    ys, xs = np.nonzero(part)
    w, h = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
    area = int(part.sum())
    hot = int(((hsv[..., 2] >= 225) & (hsv[..., 0] >= 14) & part).sum())
    if name == 'blacksmith' and area > 60:
        return 'forge'
    if hot >= 2 and h >= w:
        if name == 'lair' or name.startswith(('cave_', 'graveyard_')):
            return 'den_torch'
        return 'candle' if area <= 14 else 'torch'
    return 'window'


def load_manual(name: str) -> list[dict]:
    p = DIR / f'{name}_lights.json'
    if not p.exists():
        return []
    try:
        return [e for e in json.loads(p.read_text()) if e.get('manual')]
    except (json.JSONDecodeError, AttributeError):
        return []


def detect(name: str, rgba: np.ndarray) -> tuple[list[dict], list[np.ndarray], list[dict]]:
    """Light entries and, for each, the mask of its painted light pixels (may be empty), plus
    the manual "off" entries (kept in the json so the next export still knows them)."""
    core = light_core(rgba)
    sat = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)[..., 1]
    manual = load_manual(name)
    claimed: dict[int, list[np.ndarray]] = {i: [] for i in range(len(manual))}
    lights: list[dict] = []
    masks: list[np.ndarray] = []
    for part in groups(core):
        ys, xs = np.nonzero(part)
        c = np.array([xs.mean(), ys.mean()])
        best, bd = -1, MANUAL_SNAP
        for i, m in enumerate(manual):
            d = float(np.hypot(*(c - np.array(m['pos']))))
            if d <= bd:
                best, bd = i, d
        if best >= 0:
            claimed[best].append(part)
            continue
        if sat[part].mean() < 170:
            continue    # pale highlights (bone, gold trim lit by the sun), not a light
        col = rgba[..., :3][part].astype(np.float32).mean(0) / 255.0
        col = np.clip(col / max(col.max(), 1e-3), 0, 1)
        lights.append({'pos': [round(float(c[0]), 1), round(float(c[1]), 1)],
                       'kind': auto_kind(name, rgba, part),
                       'color': [round(float(x), 3) for x in col], 'area': int(part.sum())})
        masks.append(part)
    for i, m in enumerate(manual):
        if m.get('off'):
            continue
        mask = np.zeros(core.shape, bool)
        for p in claimed[i]:
            mask |= p
        if 'color' not in m and mask.any():
            col = rgba[..., :3][mask].astype(np.float32).mean(0) / 255.0
            m['color'] = [round(float(x), 3) for x in np.clip(col / max(col.max(), 1e-3), 0, 1)]
        m['area'] = int(mask.sum())
        lights.append(m)
        masks.append(mask)
    masks = [refine(rgba, L, m) for L, m in zip(lights, masks)]
    order = sorted(range(len(lights)), key=lambda i: (lights[i]['pos'][1], lights[i]['pos'][0]))
    return [lights[i] for i in order], [masks[i] for i in order], [m for m in manual if m.get('off')]


def refine(rgba: np.ndarray, light: dict, mask: np.ndarray) -> np.ndarray:
    """A flame is its hot body (yellow/white, the brightest pixels) plus a 1 px rim of bright
    orange; the lit wall/table pixels around it (orange, slightly less bright) are halo.
    Holes (white-hot centers with almost no saturation) are filled."""
    if not mask.any():
        return mask
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.int32)
    h, v = hsv[..., 0], hsv[..., 2]
    near = cv2.dilate(mask.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
    if light['kind'] in FLAMES:
        seed = near & ((v >= 248) | ((h >= 17) & (v >= 220)))
        if seed.sum() >= 2:
            rim = cv2.dilate(seed.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
            mask = (seed | (rim & mask & (v >= 190)))
    elif light['kind'] in ('window', 'lantern'):
        # the dimmer orange edge of the lit pane belongs to the glass too
        s = hsv[..., 1]
        pane = (h >= 4) & (h <= 30) & (s >= 170) & (v >= 105)
        for _ in range(2):
            mask = mask | (cv2.dilate(mask.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & pane)
    return _fill_holes(mask | (near & (v >= 240) & _enclosed(mask)))


def _enclosed(mask: np.ndarray) -> np.ndarray:
    return _fill_holes(cv2.dilate(mask.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool))


def _fill_holes(mask: np.ndarray) -> np.ndarray:
    m = np.pad(mask, 1).astype(np.uint8)
    flood = m.copy()
    ff = np.zeros((m.shape[0] + 2, m.shape[1] + 2), np.uint8)
    cv2.floodFill(flood, ff, (0, 0), 1)
    holes = flood == 0
    return (m.astype(bool) | holes)[1:-1, 1:-1]


def remove_halo(rgb: np.ndarray, alpha: np.ndarray, lights: list[dict], masks: list[np.ndarray],
                core_all: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Removes the painted glow: per light, the local mean (Lab) around it versus the median of a
    ring just outside its halo gives a smooth 'illumination' field. Each pixel's lightness is
    divided by the field's lightness gain and the field's warm chroma excess is subtracted, so
    detail stays crisp (no blur on the pixels themselves), only the light is taken out."""
    f = rgb.astype(np.float32) / 255.0
    lab = cv2.cvtColor(f, cv2.COLOR_RGB2Lab)
    valid = (alpha > 0) & ~cv2.dilate(core_all.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
    vm = valid.astype(np.float32)
    gain = np.ones(alpha.shape, np.float32)
    shift = np.zeros(alpha.shape + (2,), np.float32)
    floor_ab = np.full(alpha.shape + (2,), -200.0, np.float32)
    strength = np.zeros(alpha.shape, np.float32)
    for L, mask in zip(lights, masks):
        r = float(HALO_R.get(L['kind'], 16)) * float(L.get('halo_scale', 1.0))
        src = mask if mask.any() else _dot(alpha.shape, L['pos'])
        d = cv2.distanceTransform((~src).astype(np.uint8), cv2.DIST_L2, 5)
        w = np.clip(1.0 - d / r, 0.0, 1.0) ** 0.7
        ring = valid & (d > r) & (d < r * 1.8)
        if ring.sum() < 8:
            continue
        ref = np.median(lab[ring], axis=0)
        sig = max(1.5, r / 5.0)
        num = cv2.GaussianBlur(lab * vm[..., None], (0, 0), sig)
        den = cv2.GaussianBlur(vm, (0, 0), sig)[..., None] + 1e-4
        local = num / den
        warm = np.clip((local[..., 2] - ref[2]) / 6.0, 0.0, 1.0)     # b: yellow/orange excess
        k = w * warm
        g = 1.0 + (np.clip((local[..., 0] + 4.0) / (ref[0] + 4.0), 1.0, 4.0) - 1.0) * k
        ex = np.clip(local[..., 1:] - ref[1:], 0.0, None) * k[..., None]
        upd = g > gain
        gain = np.where(upd, g, gain)
        shift = np.where(upd[..., None], ex, shift)
        floor_ab = np.where(upd[..., None], np.minimum(lab[..., 1:], ref[1:]), floor_ab)
        strength = np.maximum(strength, k)
    out = lab.copy()
    out[..., 0] = lab[..., 0] / gain
    # never push a pixel cooler than the surrounding material (no blue mortar lines)
    out[..., 1:] = np.maximum(lab[..., 1:] - shift, floor_ab) / np.sqrt(gain)[..., None]
    rgb2 = np.clip(cv2.cvtColor(out, cv2.COLOR_Lab2RGB), 0.0, 1.0)
    return (rgb2 * 255.0 + 0.5).astype(np.uint8), strength


def _dot(shape: tuple, pos: list) -> np.ndarray:
    m = np.zeros(shape, bool)
    x, y = int(round(pos[0])), int(round(pos[1]))
    m[np.clip(y, 0, shape[0] - 1), np.clip(x, 0, shape[1] - 1)] = True
    return m


def unlit(base: np.ndarray, alpha: np.ndarray, lights: list[dict], masks: list[np.ndarray]) -> np.ndarray:
    """Flames/forge fire: inpainted from the (already de-haloed) surroundings and darkened.
    Windows/lanterns: dark glass that keeps the pane's light pattern faintly."""
    out = base.copy()
    fire = np.zeros(alpha.shape, bool)
    for L, m in zip(lights, masks):
        if L['kind'] in FLAMES or L['kind'] == 'forge':
            fire |= m
    if fire.any():
        filled = cv2.inpaint(np.ascontiguousarray(out), fire.astype(np.uint8), 2, cv2.INPAINT_TELEA)
        out[fire] = (filled[fire].astype(np.float32) * 0.6).astype(np.uint8)
    glass = np.array([0.42, 0.48, 0.62], np.float32)
    for L, m in zip(lights, masks):
        if L['kind'] in ('window', 'lantern') and m.any():
            v = base[m].astype(np.float32).max(1, keepdims=True) / 255.0
            out[m] = np.clip((14.0 + 46.0 * v) * glass * 1.6, 0, 255).astype(np.uint8)
        elif L['kind'] == 'forge' and m.any():
            # cold forge: soot and ash, keeps a hint of the painted shapes
            v = base[m].astype(np.float32).mean(1, keepdims=True) / 255.0
            out[m] = np.clip(12.0 + 40.0 * v * np.array([1.0, 0.9, 0.85]), 0, 255).astype(np.uint8)
    return out


def emit_map(lights: list[dict], masks: list[np.ndarray], shape: tuple) -> np.ndarray:
    data = np.zeros(shape + (4,), np.uint8)
    for i, (L, m) in enumerate(zip(lights, masks)):
        if not m.any():
            continue
        code = KIND_CODE[L['kind']]
        zone = m.copy()
        if L['kind'] in FLAMES or L['kind'] == 'forge':
            up = m.copy()
            for _ in range(2):
                up[:-1] |= up[1:]      # grow upward
            zone = up | cv2.dilate(m.astype(np.uint8), np.ones((1, 3), np.uint8)).astype(bool)
        ys, xs = np.nonzero(m)
        bottom = ys.max()
        zy, zx = np.nonzero(zone & (data[..., 0] == 0))
        data[zy, zx, 0] = code
        data[zy, zx, 1] = i
        data[zy, zx, 2] = np.clip(bottom - zy, 0, 255)
        data[zy, zx, 3] = 255
    return data


def main() -> None:
    names = sys.argv[1:] or sorted(p.stem for p in DIR.glob('*.png')
                                   if not p.stem.endswith(('_base', '_emit', '_emitmap')))
    previews = []
    for name in names:
        rgba = np.asarray(Image.open(DIR / f'{name}.png').convert('RGBA')).copy()
        alpha = rgba[..., 3]
        lights, masks, off = detect(name, rgba)
        core_all = np.zeros(alpha.shape, bool)
        for m in masks:
            core_all |= m
        rgb, halo = remove_halo(rgba[..., :3], alpha, lights, masks, core_all)
        rgb = unlit(rgb, alpha, lights, masks)
        base = np.dstack([rgb, alpha])
        base[alpha == 0] = 0
        emit = np.zeros_like(rgba)
        emit[core_all] = rgba[core_all]
        emit[core_all, 3] = 255
        Image.fromarray(base).save(DIR / f'{name}_base.png')
        Image.fromarray(emit).save(DIR / f'{name}_emit.png')
        Image.fromarray(emit_map(lights, masks, alpha.shape)).save(DIR / f'{name}_emitmap.png')
        (DIR / f'{name}_lights.json').write_text(json.dumps(lights + off, indent=1))
        print(f'{name}: {int(core_all.sum())} light px, {len(lights)} lights: '
              + ', '.join(f"{L['kind']}@{L['pos']}" for L in lights))
        previews.append(preview(rgba, base, emit, halo, lights, masks))
    if previews:
        W = max(p.width for p in previews)
        H = sum(p.height for p in previews) + 6 * len(previews)
        sheet = Image.new('RGBA', (W, H), (30, 30, 30, 255))
        y = 0
        for p in previews:
            sheet.alpha_composite(p, (0, y))
            y += p.height + 6
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save('art/buildings-lights-preview.png')


def preview(rgba, base, emit, halo, lights, masks) -> Image.Image:
    h, w = rgba.shape[:2]
    bg = np.full((h, w, 4), (40, 40, 40, 255), np.uint8)

    def over(img: np.ndarray) -> Image.Image:
        im = Image.fromarray(bg.copy())
        im.alpha_composite(Image.fromarray(img))
        return im

    mk = (base.astype(np.float32) * 0.45).astype(np.uint8)
    mk[..., 3] = base[..., 3]
    hv = (halo * 255).astype(np.uint8)
    mk[..., 1] = np.maximum(mk[..., 1], hv)
    for L, m in zip(lights, masks):
        mk[m, :3] = PREVIEW_COL[L['kind']]
    panels = [over(rgba), over(base), over(emit), over(mk)]
    d = ImageDraw.Draw(panels[3])
    for L in lights:
        x, y = L['pos']
        c = PREVIEW_COL[L['kind']]
        d.ellipse((x - 3, y - 3, x + 3, y + 3), outline=c)
    out = Image.new('RGBA', (w * 4 + 18, h), (30, 30, 30, 255))
    for i, p in enumerate(panels):
        out.alpha_composite(p, (i * (w + 6), 0))
    return out


if __name__ == '__main__':
    main()
