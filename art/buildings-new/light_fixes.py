"""Manual light kinds for the new buildings (export_lights.py keeps entries with "manual")."""
import json
from pathlib import Path
W, L, O = 'window', 'lantern', 'off'
FIX = {
    'guard_tower_l2': [([11.1, 125.2], L)],
    'guard_tower_l3': [([69.0, 90.4], W), ([115.6, 94.4], O), ([110.1, 154.1], W)],
    'marketplace_l1': [([99.5, 105.4], L)],
    'marketplace_l2': [([118.4, 73.6], W), ([81.6, 117.3], L)],
    'marketplace_l3': [([131.0, 95.0], W)],
    'guild_ranger_l2': [([156.2, 70.2], W), ([121.3, 109.7], W)],
    'guild_ranger_l3': [([45.0, 103.3], W), ([28.5, 131.0], W), ([57.9, 144.7], W)],
    'graveyard_l2': [([128.1, 75.3], W), ([90.6, 84.5], W), ([171.3, 121.3], L), ([119.7, 132.1], L)],
    'graveyard_l3': [([136.4, 88.4], W), ([96.3, 92.4], W), ([189.5, 130.9], L), ([138.1, 155.4], L)],
    # the warm-lit fangs inside the cave mouth are painted glow, not flames: kept in the base art
    'cave_l3': [([148.4, 101.0], O), ([122.2, 101.8], O), ([91.8, 112.8], O), ([79.1, 115.0], O),
                ([160.0, 115.5], O), ([113.8, 120.7], O), ([144.8, 123.0], O)],
}
for k, fx in FIX.items():
    p = Path(f'assets/buildings/{k}_lights.json')
    ents = [e for e in json.loads(p.read_text()) if e.get('manual')] if p.exists() else []
    for pos, kind in fx:
        e = {'pos': pos, 'manual': True}
        if kind == O:
            e.update(kind='window', off=True)
        else:
            e['kind'] = kind
        ents.append(e)
    p.write_text(json.dumps(ents, indent=1))
