"""Writes the prompts + jobs for the per-level looks of the older buildings (warriors' guild,
tavern, blacksmith) and the new top levels of the rangers' guild and marketplace.
Image 1 = the current in-game source (the established design), image 2 (+3) = castle sources for
camera and style. Usage: python art/old-levels/make_prompts.py, then python art/old-levels/gen.py <sfx> key..."""
import json
D = 'art/old-levels/prompts'
S = 'art/env/src'
COMMON = """
Keep EXACTLY the same camera as image 1 (classic 2:1 isometric, same height and tilt, same orientation, do not mirror or rotate): the same side faces the viewer and the entrance stays where it is in image 1. Same pixel-art rendering, dark outline, same materials and dark desaturated dusk palette as image 1 and image 2 (muted colours, not bright or saturated), same lighting as image 1 (soft light from the upper left, warm lit windows and flames).

Important:
- NO trees, NO bushes, NO grass, NO cobblestone, NO paved yard, NO stairs leading off, NO ground platform, NO base slab, NO plinth, NO tile under it. The building and its props stand directly on nothing, as a cut-out sprite that will be placed on the game terrain. The bottom of the walls, posts and props ends cleanly at the ground line.
- Background: perfectly flat pure green #00FF00 everywhere around the sprite, no shadow on the background, no gradient, no text, no labels, no frame.
- Crisp pixel art (art pixels about 4x4 screen pixels), no blur, no anti-aliased glow halo onto the background.
- The whole sprite fills about 80% of the image width, centered, nothing cropped.
"""
HEAD = ("Image 1 is the finished in-game sprite of the {name} ({lv}) in an isometric dark-medieval pixel-art "
        "strategy game. Image 2 is another finished sprite from the same game (the castle), for camera angle and style only.\n\n")
J = {
    'guild_warrior_l1': (
        "Warriors' Guild", 'Level II', [f'{S}/guild_warrior-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME warriors' guild at its earlier Level I: the same design language, but smaller and simpler. "
        "A single modest one-storey timber hall with wooden plank walls on a low stone footing, one steep dark brown shingle roof (no side wings, no dormers), "
        "the same dark red banner with crossed golden swords hanging by the arched wooden door, one wall torch by the door, "
        "a simple wooden weapon rack with a few swords and spears and a wooden training dummy beside it, a couple of barrels. "
        "Mostly wood, rough and humble. It must read as the humble beginning of the guild in image 1: clearly smaller (about 60% of the bulk), fewer wings, more wood."),
    'guild_warrior_l3': (
        "Warriors' Guild", 'Level II', [f'{S}/guild_warrior-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME warriors' guild grown into its Level III: keep the timber hall of image 1 fully recognisable (same roof shapes, same dark red banner with crossed golden swords, same arched door with torches), "
        "but bigger: add a solid two-storey STONE wing on the left side (dark blue-grey stone blocks like the castle, crenellated top or slate roof, narrow lit windows), "
        "and right against the front right wall a small compact TRAINING YARD (touching the building, not spread out) with a short low wooden fence, two straw training dummies, a weapon rack with swords, spears and shields. "
        "A second smaller red banner. It must read as the same guild, grown."),
    'guild_warrior_l4': (
        "Warriors' Guild", 'Level II', [f'{S}/guild_warrior-v3.png', f'{S}/castle_l2-v3.png', f'{S}/castle_l3-v3.png'],
        "Image 3 is the castle at its top level (for style only).\n\n"
        "Draw ONE game sprite of the SAME warriors' guild grown into its Level IV grand GUILD HALL: keep the timber hall of image 1 recognisable at its heart (same steep dark brown shingle roofs, same dark red banner with crossed golden swords over the arched door, wall torches), "
        "but make it a grand guild hall, NOT a castle: the big half-timbered hall with its steep dark brown shingle roofs stays the main, most visible part, now larger and taller (two storeys on a stone ground floor), with a stone wing on the left, "
        "and TWO slim square stone towers at the back corners with pointed dark slate roofs and red pennant flags (smaller than the hall roofs), "
        "several dark red banners with crossed golden swords, a grand arched door with two burning torches, a compact training yard with two dummies and a weapon rack touching the front right wall, "
        "no curtain walls and no crenellated fortress walls, "
        "several warm lit windows. A mighty warriors' hall, the pinnacle of the guild in image 1, still compact enough to be one building."),
    'tavern_l1': (
        'Tavern', 'Level II', [f'{S}/tavern-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME tavern at its earlier Level I small inn: the same design language, but smaller and simpler. "
        "A small one-storey half-timbered cottage inn with the same dark red tile roof, ONE stone chimney with a little grey smoke rising, "
        "a small arched wooden door with the hanging beer-mug sign and one lantern beside it, two warm lit windows, "
        "a SMALL terrace on the left with one wooden table and a bench and a short wooden fence (no canvas awning), two barrels. "
        "It must read as the humble beginning of the tavern in image 1: clearly smaller (about 60% of the bulk), fewer parts."),
    'tavern_l3': (
        'Tavern', 'Level II', [f'{S}/tavern-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME tavern grown into its Level III bigger inn: keep image 1 fully recognisable (same dark red tile roof, same stone chimneys (with NO smoke at all: no smoke, no steam above the chimneys), same hanging beer-mug sign, same door, same terrace with canvas awning), "
        "but bigger: add an extra two-storey half-timbered WING on the right with its own dark red roof and lit windows, "
        "a larger terrace with MORE wooden tables and benches, several hanging LANTERNS along the terrace and the front, more barrels and crates. "
        "It must read as the same inn, grown."),
    'tavern_l4': (
        'Tavern', 'Level II', [f'{S}/tavern-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME tavern grown into its Level IV grand tavern and inn: keep image 1 recognisable at its heart (same dark red tile roofs, same stone chimneys (with NO smoke at all: no smoke, no steam above the chimneys), same hanging beer-mug sign, same terrace with canvas awning and tables), "
        "but make it a grand three-storey coaching inn: a tall half-timbered main house on a stone ground floor with a wooden balcony, two wings, dormers, many warm lit windows, "
        "a big terrace with many tables and benches under awnings, hanging lanterns, a large beer-mug sign, barrels and crates. All props stay close to the building (nothing scattered far away). "
        "The famous inn of the kingdom, the pinnacle of the tavern in image 1, still compact enough to be one building."),
    'blacksmith_l1': (
        'Blacksmith', 'Level II', [f'{S}/blacksmith-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME blacksmith at its earlier Level I: a simple open FORGE SHED, seen from the same diagonal isometric angle as image 1 (a corner points toward the viewer). A small open-sided shed on rough timber posts with a dark shingle roof like image 1 (no floor, no ground patch under it, posts stand on nothing), "
        "a small stone forge hearth with a short stone chimney and a glowing fire, ONE anvil on a wooden stump in front, a water barrel, a few tools on the wall, a small pile of coal. "
        "No stone house, no second roof. It must read as the humble beginning of the smithy in image 1: clearly smaller (about half the bulk), mostly wood."),
    'blacksmith_l3': (
        'Blacksmith', 'Level II', [f'{S}/blacksmith-v3.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME blacksmith grown into its Level III bigger smithy: keep image 1 fully recognisable (the same tall stone chimney, the same stone forge with its glowing arched fire, the same open timber workshop with dark shingle roof, the anvil in front), "
        "but bigger: add a SECOND stone forge with its own glowing fire and a second chimney on the other side, a two-storey stone workshop house part, "
        "ARMOR RACKS with helmets, chainmail and breastplates, weapon racks with swords and axes, shields on the wall, two anvils, a grinding wheel, quenching barrels, a coal pile. "
        "It must read as the same smithy, grown."),
    'guild_ranger_l3': (
        "Rangers' Guild", 'Ranger Hall', [f'{S}/guild_ranger_l3-v3.png', f'{S}/castle_l2-v3.png', f'{S}/guild_ranger_l2-v3.png'],
        "Image 3 is the same guild at its previous level (for the design language).\n\n"
        "Draw ONE game sprite of the SAME rangers' guild grown into a grander level: keep the hall of image 1 fully recognisable (same dark moss-covered slate roofs, same wooden lookout turret on top, same half-timbered walls on a stone footing, same green banner with the golden bow, archery targets), "
        "but bigger: add a second timber-and-stone WING, a tall wooden WATCHTOWER with a pointed roof and a green pennant flag, more green banners with the golden bow, "
        "an ARCHERY RANGE at the front right with three round straw targets and a bow-and-arrow rack, a few barrels and quivers. It must read as the same guild, grown."),
    'guild_ranger_l4': (
        "Rangers' Guild", 'Ranger Hall', [f'{S}/guild_ranger_l3-v3.png', f'{S}/castle_l2-v3.png', f'{S}/castle_l3-v3.png'],
        "Image 3 is the castle at its top level (for style only).\n\n"
        "Draw ONE game sprite of the SAME rangers' guild grown into its grand top-level RANGER LODGE: keep the hall of image 1 recognisable at its heart (same dark moss-covered slate roofs, wooden lookout turret, half-timbered walls on stone, green banner with the golden bow), "
        "but make it grand: a large hall with two wings, TWO tall timber watchtowers with pointed roofs and green pennant flags, a stone ground floor, several green banners with the golden bow, many warm lit windows, "
        "an archery range at the front right with several targets, bow racks, antlers over the door. The pinnacle of the rangers' guild, still compact enough to be one building."),
    'marketplace_l3': (
        'Marketplace', 'Level III', [f'{S}/marketplace_l3-v3.png', f'{S}/castle_l2-v3.png', f'{S}/marketplace_l2-v3.png'],
        "Image 3 is the same market at its previous level (for the design language).\n\n"
        "Draw ONE game sprite of the SAME marketplace grown into a grand TRADE HALL: keep image 1 fully recognisable (same red-brown tile roofs, same stone walls and arched door, same dark red hanging sign with golden scales, same canvas and red-striped awnings over the stalls), "
        "but MUCH bigger and grander (about 1.6x the bulk): a large two-storey stone-and-timber trade hall with a second hall wing, a covered open market arcade with stone arches on the front left, a tall square stone BELL TOWER with a bell visible and a pointed tile roof with a red pennant, "
        "MORE market stalls with canvas and striped awnings around the front, crates of apples and vegetables, barrels, sacks, potion bottles, hanging lanterns, warm lit windows. "
        "It must read as the same market, grown into the trade centre of the kingdom."),
    'guild_knight_l4': (
        "Knights' Guild", "Paladin's Hall", ['art/old-levels/refs/guild_knight_l4_old.png', f'{S}/castle_l2-v3.png', 'art/old-levels/refs/guild_knight_l3_old.png'],
        "Image 3 is the same guild one level lower (the new top level must look clearly bigger and different from it).\n\n"
        "Draw ONE game sprite of the SAME knights' guild grown into its top level KNIGHTS' CITADEL: keep image 1 recognisable at its heart (same dark blue-grey stone, crenellated keep, dark red banners with the golden lion, knight statues and the stone stairs at the entrance), "
        "but clearly grander: a taller central keep with a pointed dark slate roof and a golden finial, four corner towers with pointed slate roofs and red pennants, a proper twin-towered GATEHOUSE at the lower right with a raised portcullis and two burning torches, "
        "a small timber STABLE wing with a shingle roof and a horse trough on the left, a jousting lance rack and a tilt barrier, many dark red banners with the golden lion, several warm lit windows. "
        "The pinnacle of the knights' guild, still compact enough to be one building."),
    'guild_berserker_l4': (
        "Berserkers' Guild", 'Hall of Fury', ['art/old-levels/refs/guild_berserker_l4_old.png', f'{S}/castle_l2-v3.png'],
        "Draw ONE game sprite of the SAME berserkers' guild grown into its top level grand HALL OF FURY: keep image 1 recognisable at its heart (same dark stone and timber long hall, same huge horned bull skull over the entrance, same dark red banners with the white wolf head, same burning fire braziers on the towers, rough rocks at the base), "
        "but clearly grander: a much larger and taller long hall with carved dragon-head roof beams, two massive square stone towers with burning braziers on top, a fighting pit ring of wooden stakes at the front right, "
        "more war banners, shields and crossed axes on the walls, bone totems, warm firelight in the doorway and windows. Savage and mighty, still compact enough to be one building."),
}
jobs = {}
for k, (name, lv, refs, body) in J.items():
    with open(f'{D}/{k}.txt', 'w') as f:
        f.write(HEAD.format(name=name, lv=lv) + body + '\n' + COMMON)
    jobs[k] = refs
json.dump(jobs, open(f'{D}/jobs.json', 'w'), indent=1)
