"""Writes the image-model prompts and the ref list per sprite (art/buildings-new/prompts/)."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, 'tools/art')
from tone_match import tone_match  # noqa: E402

D = Path('art/buildings-new')
NAMES = {'guard_tower': 'guard tower', 'marketplace': 'marketplace', 'guild_ranger': "rangers' guild",
         'graveyard': 'graveyard (a monster lair)', 'cave': 'mountain cave (a monster lair)'}
DESC = {
    'guard_tower_l1': ('Level I "Watchtower"', 'a tall NARROW wooden watchtower on four timber legs with diagonal cross-braces, a small square lookout platform with a wooden railing and a pitched wooden shingle roof, a red pennant flag on a pole on top, a wooden ladder, a few short pointed wooden stakes at its base. Slim and tall, much taller than wide.'),
    'guard_tower_l2': ('Level II "Stone Tower"', 'a tall NARROW square tower of grey stone blocks with a small arched wooden door at the bottom, a red banner with a golden emblem hanging on its front wall, topped by a wooden lookout gallery with a railing and a pitched wooden shingle roof with a red pennant flag. Slim and tall.'),
    'guard_tower_l3': ('Level III "Fortified Tower"', 'a tall square stone keep tower with crenellated battlements, a small pointed red-tiled roof turret on top with a red flag, a red banner with a golden emblem on the wall, an arched door, a warm lit window and a wall torch, plus a lower crenellated stone wing attached on its left. Taller and stronger than a simple tower, still clearly a tower (taller than wide).'),
    'marketplace_l1': ('Level I "Trade Post"', 'an open market stall: a beige cloth canopy with a scalloped edge on wooden poles, wooden counters and crates full of red apples and green produce, barrels, sacks, a small hanging lantern.'),
    'marketplace_l2': ('Level II "Marketplace"', 'a small grey-stone shop with a red clay tile roof and a stone chimney, an arched wooden door, a hanging red banner with golden scales, a beige cloth awning stall with fruit crates on the left, a red cloth awning on the right, barrels, crates, a table with blue and red potion bottles, warm lanterns and lit windows.'),
    'marketplace_l3': ('Level III "Trade Hall"', 'a bigger two-storey timber-framed stone trade hall with a red clay tile roof, a dormer, a stone chimney and a red flag, an arched door, a red-and-white striped awning stall and beige awnings in front with crates of fruit, barrels, a potion stand, warm lanterns and lit windows.'),
    'guild_ranger_l1': ('Level I "Ranger Hut"', 'a small open-sided log hut with a mossy wooden shingle roof on rough log posts, a few wooden steps, a round straw archery target with red rings on a stand, a barrel, a bow rack.'),
    'guild_ranger_l2': ('Level II "Ranger Lodge"', 'a log-and-timber lodge on a low rough stone base, dark wooden shingle roof with green moss and two gables, warm lit windows, a covered porch, a green banner with a bow emblem, a barrel.'),
    'guild_ranger_l3': ('Level III "Ranger Hall"', 'a larger timber ranger hall on a rough stone base with a mossy dark shingle roof, a central wooden lookout cupola with a pyramid roof, green banners with a golden bow emblem, warm lit windows, porches with log posts, two round archery targets, barrels.'),
    'graveyard_l1': ('Level I "Burial Ground"', 'a small square burial plot enclosed by a low black iron spiked fence with small stone corner posts, one large stone cross, a few small gravestones and crosses, a fresh dirt grave mound, dark mossy grass inside the fence.'),
    'graveyard_l2': ('Level II "Cemetery"', 'a low mossy grey stone wall enclosure with square stone pillars, a small gothic stone chapel with a dark slate roof and a stone cross on its gable, a warm glowing arched window, a stone arch gateway with a black iron gate, gravestones and crosses, iron lanterns with warm light, a small leafless dead tree.'),
    'graveyard_l3': ('Level III "Necropolis"', 'a bigger enclosure of mossy grey stone walls with pointed pinnacles, a gothic stone mausoleum chapel with sharp spires and crosses, a tall warm glowing arched window and door, dark purple banners with a white skull, hooded stone statues, gravestones, a stone arch gateway with an iron gate, iron lanterns with warm light.'),
    'cave_l1': ('Level I "Cave Entrance"', 'a low mound of dark grey blocky rock with a dark arched cave opening, a little dull moss on top, a few loose rocks around it.'),
    'cave_l2': ('Level II "Cave Lair"', 'a bigger hill of dark grey blocky rock with a large cave mouth fringed with stone stalactite fangs, dim warm firelight deep inside, stalagmites at the entrance, dull moss patches, scattered bones.'),
    'cave_l3': ('Level III "Deep Cave"', 'a large dark rocky mountain crowned with jagged sharp rock spikes, a huge fanged cave mouth with firelight inside, two stone pedestal fire braziers flanking the entrance, red banners with crossed white pickaxes on poles, bones and a skull.'),
}
LAIR = {'graveyard', 'cave'}


def kind_of(key: str) -> str:
    return key.rsplit('_l', 1)[0]


def prompt(key: str) -> str:
    k = kind_of(key)
    lvl, desc = DESC[key]
    style_refs = 'the castle and the wolf den' if k in LAIR else "the castle and the warriors' guild"
    if k == 'graveyard':
        ground = ('The enclosure walls and fence stand directly on nothing; the ground INSIDE the enclosure may '
                  'show dark grass and dirt, but there is NO ground outside the walls, no slab and no thick base '
                  'with side faces.')
    elif k == 'cave':
        ground = ('The rock mound stands directly on nothing; the cave floor just inside the mouth may show dark '
                  'earth, but there is NO ground around the rocks, no slab and no thick base with side faces.')
    else:
        ground = ('The building and its props stand directly on nothing, as a cut-out sprite that will be placed '
                  'on the game terrain. The bottom of the walls, posts and props ends cleanly at the ground line.')
    palette = {
        'cave': (' Use a DARK dusk palette: dark cool blue-grey stone (not light grey, not beige), deep muted olive '
                 'moss (not bright green), like the castle stone in image 3.'),
        'graveyard': ' Keep it dark and gloomy: dark grey stone, deep muted moss, only the windows and lanterns glow.',
    }.get(k, ' Use the same dark, desaturated dusk palette as images 3 and 4 (muted colours, not bright or saturated).')
    fill = 'height' if k == 'guard_tower' else 'width'
    return f"""Image 1 is the approved concept of the {lvl} {NAMES[k]} for an isometric dark-medieval pixel-art strategy game; image 2 is a larger concept view of the same building family (for detail and materials only; follow image 1 for the shape of this level). Images 3 and 4 are finished in-game sprites from the same game ({style_refs}): copy their camera angle (classic 2:1 isometric, same height and tilt), their pixel-art rendering style, dark outline, palette and lighting (soft light from the upper left, warm glowing windows and flames).

Draw ONE game sprite of the {lvl} {NAMES[k]} exactly as designed in image 1: {desc}
Keep the same side, orientation and viewpoint as image 1 (do not mirror or rotate it). The main mass sits toward the upper left, the entrance faces the viewer on the lower right side.{palette}

Important:
- NO trees, NO bushes, NO grass tufts around it, NO cobblestone, NO ground platform, NO base slab, NO plinth, NO tile under it. {ground}
- Background: perfectly flat pure green #00FF00 everywhere around the sprite, no shadow on the background, no gradient, no text, no labels, no frame.
- Crisp pixel art (art pixels about 4x4 screen pixels), no blur, no anti-aliased glow halo onto the background.
- The whole sprite fills about 80% of the image {fill}, centered, nothing cropped.
"""


def refs(key: str) -> list[str]:
    k = kind_of(key)
    big = D / 'refs' / f'{key}-x4.png'
    main = D / 'refs' / f'{k}_main.png'
    im = Image.open(D / 'refs' / f'{key}.png').convert('RGBA')
    if k == 'cave':   # the cave concept is too light: tone-match the refs first
        im = Image.fromarray(tone_match(np.asarray(im), 0.85))
        mim = Image.fromarray(tone_match(np.asarray(Image.open(main).convert('RGBA')), 0.85))
        main = D / 'refs' / 'cave_main-tm.png'
        mim.save(main)
    im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(big)
    style = ['art/env/src/castle-v3.png',
             'art/env/src/lair-v3.png' if k in LAIR else 'art/env/src/guild_warrior-v3.png']
    return [str(big), str(main)] + style


if __name__ == '__main__':
    jobs = {}
    for key in DESC:
        (D / 'prompts' / f'{key}.txt').write_text(prompt(key), encoding='utf8')
        jobs[key] = refs(key)
    (D / 'prompts' / 'jobs.json').write_text(json.dumps(jobs, indent=1))
    print(len(jobs), 'prompts')
