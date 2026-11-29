"""Manual light kinds for content batch 3 (export_lights.py keeps entries with "manual").
The auto detector of export_lights.py tags gold banner emblems, brass armillary spheres, mushroom
caps and lava as lights and many lit windows as torches. Here every detected glow group is
re-classified by rules on its shape (light_feat.py) and written as a manual entry; then run
python tools/art/export_lights.py <keys>. Per-key exceptions are in FORCE (pos -> kind/'off')."""
import json
import sys
from pathlib import Path
sys.path.insert(0, 'art/buildings-c3')
from light_feat import feats  # noqa: E402


def kind_for(key: str, f: dict) -> str:
    w, h, area, fill, white = f['w'], f['h'], f['area'], f['fill'], f['white']
    if key == 'dragon_lair':                      # lava: forge-like breathing glow
        return 'forge' if area >= 40 else 'off'
    if key.startswith('bog_mother_lair'):         # glowing mushroom caps: only the candle is a light
        return 'candle' if white >= 3 else 'off'
    if f['red_ring'] >= 0.4 or f['vmax'] < 232 or area <= 4:
        return 'off'                              # emblem on a red banner, gold trim, glints
    if fill < 0.2 and max(w, h) >= 18 and white < 3:
        return 'off'                              # brass armillary, gold finial, metalwork
    if w >= 2 * h and area >= 9 and white == 0:
        return 'off'                              # flat glow: mushroom cap, trim
    if white == 0:
        if fill >= 0.45 and area >= 10:
            return 'window'
        return 'candle' if area <= 60 else 'window'
    return 'torch' if area > 14 else 'candle'


FORCE: dict[str, dict[tuple, str]] = {
    'wizard_tower_l3': {(141.2, 18.8): 'off'},        # sunlit brass armillary on the tower top
    'wolf_king_den': {(189.1, 171.3): 'den_torch'},   # campfire deep in the cave
}
HERO = ('temple', 'wizard_tower', 'guild_knight', 'guild_berserker', 'monastery')

if __name__ == '__main__':
    keys = sys.argv[1:] or list(json.load(open('art/buildings-c3/prompts/jobs.json')))
    for k in keys:
        p = Path(f'assets/buildings/{k}_lights.json')
        p.write_text('[]')                        # start clean (auto detection), then re-classify
        ents = []
        for f in feats(k):
            kind = kind_for(k, f)
            if kind == 'torch' and not k.startswith(HERO):
                kind = 'den_torch'               # lairs: den torch preset (like the wolf den and cave)
            kind = FORCE.get(k, {}).get(tuple(f['pos']), kind)
            e = {'pos': f['pos'], 'manual': True}
            if kind == 'off':
                e.update(kind='window', off=True)
            else:
                e['kind'] = kind
            ents.append(e)
        p.write_text(json.dumps(ents, indent=1))
        print(k, ' '.join(f"{e['kind'] if not e.get('off') else 'off'}" for e in ents))
