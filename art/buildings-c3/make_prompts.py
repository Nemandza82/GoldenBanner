"""Writes the image-model prompts and the ref list per sprite (art/buildings-c3/prompts/).
Refs: 1) the concept stage crop (x4, primary), 2) castle_l2 source, 3) guild or wolf den source."""
import json
from pathlib import Path

from PIL import Image

D = Path('art/buildings-c3')
NAMES = {'temple': 'temple', 'wizard_tower': 'wizard tower', 'guild_knight': "knights' guild",
         'guild_berserker': "berserkers' lodge", 'monastery': 'monastery',
         'wyvern_roost': 'wyvern roost (a monster lair)', 'sacred_grove': 'sacred grove (a monster lair)',
         'swamp_lair': 'swamp lair (a monster lair)', 'bog_mother_lair': "Bog Mother's lair (a monster lair)",
         'wolf_king_den': "Wolf King's den (a boss lair)", 'bandit_lord_hold': "Bandit Lord's hold (a boss lair)",
         'bone_abbot_abbey': "Bone Abbot's abbey (a boss lair)",
         'dragon_lair': "three-headed dragon's lair (a boss lair)"}
DESC = {
    'temple_l1': ('Level I "Shrine"', 'a small chapel of grey stone blocks with a dark slate roof, a square crenellated stone bell tower at the back, an arched wooden door with candles and a small warm lantern, a dark red banner with a golden sun emblem on a pole.'),
    'temple_l2': ('Level II "Temple"', 'a larger stone chapel with a dark slate gable roof, a taller square crenellated stone tower at the back, a big arched wooden door with warm candlelight, warm lit arched windows, a dark red banner with a golden sun emblem, a few candles.'),
    'temple_l3': ('Level III "High Temple"', 'a cross-shaped stone temple with a dark ribbed stone dome topped by a golden star finial, crenellated walls and side wings, a grand arched doorway, two hooded stone statues flanking the entrance, dark red banners with a golden sun emblem, warm lit windows and candles.'),
    'temple_l4': ('Level IV "Sanctum"', 'a grand fortified stone sanctum with a central dark ribbed dome with a golden star finial, several square crenellated towers around it, a grand arched doorway with stone steps, two hooded stone statues, three dark red banners with a golden sun emblem, warm lit windows. The biggest and grandest temple.'),
    'wizard_tower_l1': ('Level I "Arcane Hut"', 'a small timber-and-stone hut with a dark shingle roof and a short square crenellated stone turret at the back, warm lit windows, a beige cloth awning on poles over a table with books and crates.'),
    'wizard_tower_l2': ('Level II "Mage Tower"', 'a round crenellated grey stone tower rising from a crenellated stone house, an arched door with candles, warm lit windows, a dark red banner with a golden sun emblem, a brass armillary sphere on a wooden stand in front, crates.'),
    'wizard_tower_l3': ('Level III "Arcane Tower"', 'a taller round crenellated stone tower crowned with a large brass armillary sphere, a slim pointed spire on the right, a crenellated stone hall, dark red banners with a golden sun emblem and a small purple banner, warm lit windows, a second brass armillary sphere in a small domed pavilion in front.'),
    'wizard_tower_l4': ('Level IV "Arcane Spire"', 'a dark grey stone arcane fortress with several slim pointed spires, a floating glowing blue-violet crystal inside a brass ring above the central tower, purple and dark red banners, warm lit windows, a grand arched doorway with torches, jagged rocks at the base. The biggest and grandest wizard tower.'),
    'guild_knight_l1': ('Level I "Training Yard"', 'an open wooden training shed with a dark shingle roof on timber posts, a low wooden fence, a weapon rack with spears, two round archery targets, a dark red banner with a golden lion on a pole.'),
    'guild_knight_l2': ("Level II \"Knights' Hall\"", 'a crenellated grey stone hall with two square crenellated towers and a wooden shed on the left, a big arched wooden door with two torches, a dark red banner with a golden lion, a spear rack and an archery target in front.'),
    'guild_knight_l3': ('Level III "Command Hall"', 'a small stone castle: tall square crenellated towers with red pennant flags, crenellated curtain walls, a big arched gate with torches, dark red banners with a golden lion, a spear rack and a wooden fence in front.'),
    'guild_knight_l4': ("Level IV \"Paladin's Hall\"", "a grand stone fortress hall with several tall square crenellated towers with red pennant flags, a grand arched gate with stone steps, two armored knight statues on pedestals flanking the steps, three dark red banners with a golden lion, warm lit windows. The biggest and grandest knights' hall."),
    'guild_berserker_l1': ('Level I "Warrior Hut"', 'a rough timber hut with a steep plank roof with crossed gable beams, a wooden lean-to, round red-and-white wooden shields leaning on the front, a wooden weapon rack, a short log fence, a warm glow in the doorway.'),
    'guild_berserker_l2': ('Level II "Berserker Lodge"', 'a Norse-style timber longhouse on a rough stone base with a steep dark plank roof with crossed gable beams, a stone chimney, a big dark red banner with a white wolf head, a horned bull skull on the wall, round wooden shields, warm lit windows and a torch.'),
    'guild_berserker_l3': ('Level III "War Lodge"', 'a large timber war lodge with a steep dark plank roof crowned with a huge horned bull skull, flanked by square rough stone towers, a big dark red banner with a white wolf head, stone fire braziers burning at the door, jagged rocks around the base.'),
    'guild_berserker_l4': ('Level IV "Hall of Fury"', 'a fortified timber-and-stone hall between tall square crenellated stone towers with fire burning on top, a huge horned bull skull hanging on chains over the door, dark red banners with a white wolf head, stone fire braziers at the steps, jagged rocks around the base. The biggest and grandest berserker lodge.'),
    'monastery_l1': ('Level I "Hermitage"', 'a small grey stone chapel with a dark slate roof and a small stone bell gable, an arched wooden door with a torch, a wooden lean-to porch on posts, wooden barrels.'),
    'monastery_l2': ('Level II "Monastery"', 'a stone monastery with dark slate roofs, a stone bell gable with a bell and a golden cross, an arched stone arcade (cloister) with warm lit arches, a dark red banner with a golden cross, warm lit windows.'),
    'monastery_l3': ('Level III "Abbey"', 'a larger stone abbey with a tall square bell tower with a bell and a golden cross, dark slate roofs, an arched cloister arcade with warm light, stone steps, a dark red banner with a golden cross, warm lit windows.'),
    'monastery_l4': ('Level IV "Grand Monastery"', 'a grand stone monastery church with a central dark ribbed dome with a golden cross, several wings with dark slate roofs, tall warm lit arched windows, a grand arched door with stone steps, two hooded monk statues, dark red banners with a golden cross. The biggest and grandest monastery.'),
    'wyvern_roost_l1': ('Level I "Cliff Nest"', 'a mound of dark grey blocky cliff rock with a shallow cave hollow, a big twig nest holding three pale eggs on a ledge, large curved rib bones, a small wooden plank platform, dull moss on top.'),
    'wyvern_roost_l2': ('Level II "Wyvern Roost"', 'a bigger arched cliff of dark grey blocky rock with a deep cave glowing with warm firelight, a big twig nest with pale eggs on a wooden platform, a short stone stair, dull moss patches.'),
    'wyvern_roost_l3': ('Level III "Nesting Cliff"', 'a cliff cave fortified with ruined crenellated grey stone walls and a tall square ruined tower, a glowing cave interior with a big twig nest of pale eggs, candles, a wooden table, stone steps, low ruined walls in front.'),
    'wyvern_roost_l4': ('Level IV "Wyvern Aerie"', 'a ruined grey stone fortress with tall crenellated towers and small red flags built over a glowing cliff cave, a huge horned wyvern skull mounted over the cave arch, a big twig nest of pale eggs, candles, ruined walls and steps. The biggest and grandest wyvern roost.'),
    'sacred_grove_l1': ('Level I "Boar Thicket"', 'a gnarled oak tree with a lush canopy whose roots and mossy branches form a low dark den hollow, mossy grey rocks around it, a few small brown mushrooms.'),
    'sacred_grove_l2': ('Level II "Forest Grove"', 'two gnarled ancient oak trees with lush canopies, between them an upright grey standing stone carved with a glowing golden tree rune, mossy grey rocks and short standing stones around.'),
    'sacred_grove_l3': ('Level III "Sacred Grove"', 'two big gnarled ancient oaks with lush canopies over a ring of mossy grey standing stones, a tall central standing stone carved with a glowing golden tree rune, small candles at its foot.'),
    'sacred_grove_l4': ('Level IV "Ancient Grove"', 'one colossal ancient oak with a huge lush canopy and massive spreading roots, a faint warm golden glow in the hollow of its trunk, ruined mossy stone arches and standing stones around it, small hanging lights. The biggest and grandest grove.'),
    'swamp_lair_l1': ('Level I "Hut"', 'a small crude hut of dark rotting logs with a sagging mossy thatched roof dripping with hanging moss, a small skull on the roof, a warm candle glow in the doorway, a few dead leafless branches.'),
    'swamp_lair_l2': ('Level II "Shrine"', 'a bigger rotting log hut with a mossy thatched roof dripping with moss, skulls on posts flanking the doorway, a warm candle glow inside, dead gnarled branches rising behind, small mushrooms.'),
    'swamp_lair_l3': ('Level III "Lair"', 'a larger rotting stilt hut with a mossy dripping thatched roof, a big horned skull on the front gable, ragged dark red banners with a rune, dead antler-like branches on the roof, candles on posts, a wooden plank walkway and steps.'),
    'swamp_lair_l4': ('Level IV "Brood Nest"', 'a large rotting stilt hall on a wooden plank deck, a mossy dripping thatched roof crowned with huge dead antler-like branches, a big horned skull on the front, several ragged dark red banners with a rune, candles on posts, plank steps. The biggest and grandest swamp lair.'),
    'bog_mother_lair_l1': ('Stage I "Swamp Hut"', 'a low mound of tangled rotting roots and branches covered in thick moss with a dark cave opening, orange-capped mushrooms around it, a few cattail reeds.'),
    'bog_mother_lair_l2': ('Stage II "Breeding Mound"', 'a bigger mound of tangled roots and mossy branches with a dark opening with a faint warm candle inside, orange-capped mushrooms, a skull on a pole, a small ragged dark red banner, cattail reeds.'),
    'bog_mother_lair_l3': ('Stage III "Miasma Nest"', 'a sprawling mound of tangled roots and mossy branches with big curved tusk-like bones at the opening, many orange-capped mushrooms on top, skulls on poles, a ragged dark red banner, a warm candle glow inside the dark opening.'),
    'bog_mother_lair_l4': ("Stage IV \"Bog Mother's Lair\"", 'a huge mound of tangled roots and mossy branches with dead antler branches on top, a big pale horned beast skull over the opening, huge curved tusk-like bones framing it, clusters of orange-capped mushrooms, ragged dark red banners, a warm candle glow inside. The biggest and grandest stage.'),
    'wolf_king_den': ('"Wolf King\'s Den"', 'a big rocky hill of dark grey blocky stone crowned by a huge carved stone wolf head howling at the sky, a large dark cave mouth with a warm campfire glow deep inside, jagged rock spikes around it, scattered rib bones and a skull at the entrance.'),
    'bandit_lord_hold': ('"Bandit Lord\'s Hold"', 'a fortified outlaw camp: a square palisade of sharpened wooden logs on rough stone, a tall wooden watchtower, wooden huts with ragged plank roofs inside, a campfire in the yard, torches on the corner posts, a horned bull skull over the gate, mossy rocks at the base.'),
    'bone_abbot_abbey': ('"Bone Abbot\'s Abbey"', 'a desecrated ruined gothic stone abbey with a bell gable, a tall gothic window with candlelight, an arched doorway glowing deep red inside, stone steps, hooded stone monk statues, rib bones and skulls in niches, candles, crumbling arches.'),
    'dragon_lair': ('"Three-Headed Dragon\'s Lair"', 'a huge dark jagged rock cavern mouth with three stone-grey dragon heads emerging from it, a deep glowing red-orange fiery interior, cracks of bright molten lava running across dark hexagonal basalt stone slabs in front, giant curved rib bones. The lava cracks and the cavern interior glow bright orange.'),
}
HERO = {'temple', 'wizard_tower', 'guild_knight', 'guild_berserker', 'monastery'}


def kind_of(key: str) -> str:
    return key.rsplit('_l', 1)[0] if key[-3:-1] == '_l' else key


def prompt(key: str) -> str:
    k = kind_of(key)
    lvl, desc = DESC[key]
    hero = k in HERO
    style_refs = "the castle and the warriors' guild" if hero else 'the castle and the wolf den'
    if hero:
        ground = ('The building and its props stand directly on nothing, as a cut-out sprite that will be placed '
                  'on the game terrain. The bottom of the walls, posts, steps and props ends cleanly at the ground line.')
    else:
        ground = ('The lair stands directly on nothing, as a cut-out sprite placed on the game terrain; a little '
                  'dark earth may show just inside the entrance, but there is NO ground around it, NO slab, '
                  'NO thick base with side faces, NO pond or swamp water around it. It is NOT a diorama: do not draw an isometric '
                  'block or cube of earth under it; the rocks, roots and walls simply end at the ground line.')
    palette = {
        'dragon_lair': ' Use a DARK palette: near-black basalt and dark grey rock; only the lava cracks and the fiery cavern interior glow bright orange-red.',
        'sacred_grove': ' Use a DARK dusk palette: deep muted olive-green foliage (not bright or yellow-green), dark brown bark, dark grey mossy stone.',
        'bog_mother_lair': ' Use a DARK gloomy swamp palette: dark brown roots, deep muted olive moss, dull orange mushroom caps.',
        'swamp_lair': ' Use a DARK gloomy swamp palette: dark rotting brown wood, deep muted olive moss.',
    }.get(k, ' Use the same dark, desaturated dusk palette as images 2 and 3 (muted colours, not bright or saturated).')
    return f"""Image 1 is the approved concept of the {lvl} {NAMES[k]} for an isometric dark-medieval pixel-art strategy game. Images 2 and 3 are finished in-game sprites from the same game ({style_refs}): copy their camera angle (classic 2:1 isometric, same height and tilt), their pixel-art rendering style, dark outline, palette and lighting (soft light from the upper left, warm glowing windows and flames).

Draw ONE game sprite of the {lvl} {NAMES[k]} exactly as designed in image 1: {desc}
Keep the same side, orientation and viewpoint as image 1 (do not mirror or rotate it). The entrance faces the viewer on the lower right side as in image 1.{palette}

Important:
- NO trees, NO bushes, NO grass tufts, NO reeds around it (only what is part of the design itself), NO cobblestone, NO paved yard, NO ground platform, NO base slab, NO plinth, NO tile under it. {ground}
- Background: perfectly flat pure green #00FF00 everywhere around the sprite, no shadow on the background, no gradient, no text, no labels, no frame.
- Crisp pixel art (art pixels about 4x4 screen pixels), no blur, no anti-aliased glow halo onto the background.
- The whole sprite fills about 80% of the image width, centered, nothing cropped.
"""


def refs(key: str) -> list[str]:
    k = kind_of(key)
    big = D / 'refs' / f'{key}-x4.png'
    im = Image.open(D / 'refs' / f'{key}.png').convert('RGB')
    im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(big)
    style = ['art/env/src/castle_l2-v3.png',
             'art/env/src/guild_warrior-v3.png' if k in HERO else 'art/env/src/lair-v3.png']
    return [str(big)] + style


if __name__ == '__main__':
    jobs = {}
    for key in DESC:
        (D / 'prompts' / f'{key}.txt').write_text(prompt(key), encoding='utf8')
        jobs[key] = refs(key)
    (D / 'prompts' / 'jobs.json').write_text(json.dumps(jobs, indent=1))
    print(len(jobs), 'prompts')
