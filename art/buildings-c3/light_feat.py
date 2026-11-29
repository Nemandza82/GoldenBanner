"""Features of each auto light group (for the rule-based kind fixes in light_fixes.py)."""
import json, sys
import cv2
import numpy as np
from PIL import Image
sys.path.insert(0, 'tools/art')
import export_lights as EL  # noqa: E402


def feats(k):
    rgba = np.asarray(Image.open(f'assets/buildings/{k}.png').convert('RGBA')).copy()
    core = EL.light_core(rgba)
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV).astype(np.int32)
    out = []
    for part in EL.groups(core):
        ys, xs = np.nonzero(part)
        if hsv[..., 1][part].mean() < 170:
            continue
        w, h = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
        ring = cv2.dilate(part.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool) & ~cv2.dilate(part.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & (rgba[..., 3] > 0)
        rc = rgba[..., :3][ring].astype(float).mean(0) if ring.any() else np.zeros(3)
        rh = hsv[ring]
        red_ring = float(((rh[:, 0] <= 6) | (rh[:, 0] >= 170)).mean() * (rh[:, 1] >= 110).mean()) if ring.any() else 0
        out.append(dict(pos=[round(float(xs.mean()), 1), round(float(ys.mean()), 1)], area=int(part.sum()), w=int(w), h=int(h),
                        fill=round(part.sum() / (w * h), 2), vmax=int(hsv[..., 2][part].max()),
                        white=int(((hsv[..., 2] >= 235) & (hsv[..., 1] <= 140) & part).sum()),
                        hue=round(float(hsv[..., 0][part].mean()), 1), ring=[int(c) for c in rc], red_ring=round(red_ring, 2)))
    return out


if __name__ == '__main__':
    for k in sys.argv[1:]:
        for i, f in enumerate(sorted(feats(k), key=lambda f: (f['pos'][1], f['pos'][0]))):
            print(k, i, f)
