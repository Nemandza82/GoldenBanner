"""Manual light entries for the per-level looks of art/old-levels/ (export_lights.py keeps "manual").
- l2 of tavern / blacksmith is the established sprite at the same size: its manual entries are
  copied from <kind>_lights.json; guild_warrior l1 is the established sprite smaller (scaled entries).
- guild_ranger l1/l2 and marketplace l1/l2 are the old l2/l3 sprites re-exported smaller: the old
  manual entries (git HEAD, old key) are scaled to the new size.
- new sprites: every detected glow group is classified by the batch-3 rules
  (art/buildings-c3/light_fixes.kind_for); tavern lights at the door (lanterns) become torches with
  radius 78 like the established tavern, other tavern flames are lanterns, windows energy 0.75;
  "candle" groups become windows (or lanterns when tiny); blacksmith forges are forced to 'forge'. FORCE: per key pos -> kind/'off'.
Then: python tools/art/export_lights.py <keys>.   Usage: python art/old-levels/lights.py [keys]"""
import json
import subprocess
import sys
from pathlib import Path
sys.path.insert(0, 'art/buildings-c3')
from light_feat import feats  # noqa: E402
from light_fixes import kind_for  # noqa: E402

B = Path('assets/buildings')
COPY = {'blacksmith_l2': 'blacksmith'}
# established sprite re-exported smaller as a level: manual entries of the single-look kind, scaled
SCALED_KIND = {'guild_warrior_l1': 'guild_warrior', 'tavern_l1': 'tavern'}
SCALED = {'guild_ranger_l1': 'guild_ranger_l2', 'guild_ranger_l2': 'guild_ranger_l3',
          'marketplace_l1': 'marketplace_l2', 'marketplace_l2': 'marketplace_l3',
          'guild_knight_l1': 'guild_knight_l2', 'guild_knight_l2': 'guild_knight_l3', 'guild_knight_l3': 'guild_knight_l4',
          'guild_berserker_l1': 'guild_berserker_l2', 'guild_berserker_l2': 'guild_berserker_l3',
          'guild_berserker_l3': 'guild_berserker_l4'}
NEW = ['guild_warrior_l2', 'guild_warrior_l3', 'guild_warrior_l4', 'tavern_l2', 'tavern_l3', 'tavern_l4',
       'blacksmith_l1', 'blacksmith_l3', 'guild_ranger_l3', 'guild_ranger_l4', 'marketplace_l3',
       'guild_knight_l4', 'guild_berserker_l4']
FORCE: dict[str, dict[tuple, str]] = {
    'blacksmith_l1': {(97.5, 75.5): 'forge'},
    'blacksmith_l3': {(123.5, 107.3): 'forge', (30.4, 120.3): 'forge'},
    # beer-mug sign glow stays painted (off, like the established tavern); door lanterns: 'door'
    'tavern_l2': {(222.0, 112.6): 'off', (187.8, 119.3): 'off'},  # jagged painted wall glow by the door
    'tavern_l3': {(241.8, 135.3): 'off'},
    'tavern_l4': {(264.6, 153.1): 'off', (183.9, 175.5): 'door', (222.5, 161.7): 'door'},
    'guild_knight_l4': {(155.0, 9.3): 'off', (179.4, 48.8): 'window', (163.4, 56.8): 'window'},  # gold finial
}


def forced(k: str, pos: list) -> str | None:
    """FORCE entry within 5 px of pos."""
    for (fx, fy), kind in FORCE.get(k, {}).items():
        if abs(fx - pos[0]) <= 5 and abs(fy - pos[1]) <= 5:
            return kind
    return None
# extra manual entries for copied looks (the established blacksmith forge breathes like before)
EXTRA = {'blacksmith_l2': [{'pos': [108.9, 78.6], 'manual': True, 'kind': 'forge'}]}
# tavern: lights within this box around the door (relative to the door point, sprite px) are the
# door lanterns -> torch r78
DOOR_BOX = (-40, -45, 30, 5)


def write(k: str, ents: list) -> None:
    (B / f'{k}_lights.json').write_text(json.dumps(ents, indent=1))
    print(k, ' '.join('off' if e.get('off') else e['kind'] for e in ents))


def run(k: str) -> None:
    if k in COPY:
        write(k, [e for e in json.loads((B / f'{COPY[k]}_lights.json').read_text()) if e.get('manual')] + EXTRA.get(k, []))
        return
    if k in SCALED_KIND:
        src = SCALED_KIND[k]
        f = json.loads((B / f'{k}_meta.json').read_text())['size'][0] / json.loads((B / f'{src}_meta.json').read_text())['size'][0]
        ents = [dict(e, pos=[round(e['pos'][0] * f, 1), round(e['pos'][1] * f, 1)])
                for e in json.loads((B / f'{src}_lights.json').read_text()) if e.get('manual')]
        for e in ents:
            e.pop('area', None)
        write(k, ents)
        return
    if k in SCALED:
        old = SCALED[k]
        ow = json.loads(subprocess.run(['git', 'show', f'HEAD:assets/buildings/{old}_meta.json'],
                                       capture_output=True, text=True).stdout)['size'][0]
        nw = json.loads((B / f'{k}_meta.json').read_text())['size'][0]
        f = nw / ow
        ents = json.loads(subprocess.run(['git', 'show', f'HEAD:assets/buildings/{old}_lights.json'],
                                         capture_output=True, text=True).stdout)
        out = []
        for e in ents:
            if e.get('manual'):
                e = dict(e, pos=[round(e['pos'][0] * f, 1), round(e['pos'][1] * f, 1)])
                e.pop('area', None)
                out.append(e)
        write(k, out)
        return
    p = B / f'{k}_lights.json'
    p.write_text('[]')
    meta = json.loads((B / f'{k}_meta.json').read_text())
    door = (meta['anchor'][0] + meta['door'][0], meta['anchor'][1] + meta['door'][1])
    ents = []
    for ft in feats(k):
        kind = kind_for(k, ft)
        if kind == 'candle':                     # these sprites have no candles: small lamps or lit windows
            kind = 'window' if ft['area'] >= 10 else 'lantern'
        kind = forced(k, ft['pos']) or kind
        e = {'pos': ft['pos'], 'manual': True}
        if kind == 'off':
            e.update(kind='window', off=True)
        else:
            e['kind'] = kind
            if k.startswith('tavern'):
                dx, dy = ft['pos'][0] - door[0], ft['pos'][1] - door[1]
                if kind == 'door' or kind != 'window' and DOOR_BOX[0] <= dx <= DOOR_BOX[2] and DOOR_BOX[1] <= dy <= DOOR_BOX[3]:
                    e.update(kind='torch', radius=78.0, energy=0.95)
                elif kind == 'torch':
                    e['kind'] = 'lantern'            # terrace lanterns: lamps, not open flames
                elif kind == 'window':
                    e['energy'] = 0.75
        ents.append(e)
    write(k, ents)


if __name__ == '__main__':
    for key in sys.argv[1:] or list(COPY) + list(SCALED_KIND) + list(SCALED) + NEW:
        run(key)
