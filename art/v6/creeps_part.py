# ---------------- creeps (content 6) ----------------
GAIT2 = ("Walking cycle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; "
         "the legs clearly alternate.")
AR = ("a BANDIT ARCHER (outlaw): a lean man with a dark OLIVE-GREEN hood and short hooded cape, a scruffy dark beard, a brown leather "
      "jerkin with straps over a dark red tunic, brown trousers and boots, a quiver of arrows on his back, and a plain wooden LONGBOW held in his left hand")
job('bandit_archer-walk', walk8('bandit archer', AR, GAIT2,
    "Images 2 and 3 show the BANDIT ARCHER from our concept art (his row of bow sprites, and the outlaw group portrait: he is the man with the green hood and the bow): copy his design and colors.",
    "Frames facing north show his back: hood, cape and the quiver of arrows; west and east are true side profiles with the bow in front. No shield, no sword."),
    D8, [R + 'layout-rogue8.png', R + 'bandit_archer-anim.png', R + 'bandit_archer-face.png'])
HAG = ("a BOG HAG: a hunched old witch in a ragged dark brown-olive hooded cloak covered in moss and dripping weeds, long stringy grey-white hair, "
       "a wrinkled grey-green face with a hooked nose and a snarling mouth, bony clawed hands, and a gnarled crooked wooden STAFF topped with a small "
       "animal skull and hanging twigs, held in her right hand (the skull reaches a little above her hood)")
job('bog_hag-walk', walk8('bog hag', HAG,
    "Walking cycle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; a slow hobbling shuffle, leaning on the staff, the cloak hem swings.",
    "Images 2 and 3 show the BOG HAG from our concept art (her portrait and her sprite row): copy her design and colors.",
    "Frames facing north show her back: hood and ragged mossy cloak, the staff beside her; west and east are true side profiles with the staff in front. She is hunched and a bit shorter than a man."),
    D8, [R + 'layout-rogue8.png', R + 'bog_hag-face.png', R + 'bog_hag-anim.png'])
SP_ = ("a FOREST SPIRIT: a tall gaunt humanoid made of gnarled brown bark and roots, long thin arms with twig fingers, a long wooden face with a "
       "beard of hanging moss and roots and small glowing green eyes, big branching ANTLERS of bare branches on its head, clumps of green moss and leaves "
       "on its shoulders, back and arms, and root-like legs")
DR = ("a DROWNER: a drowned corpse risen from the swamp, gaunt and hunched, grey-green bloated wet skin, long stringy wet black hair hanging over its "
      "face, pale dead eyes, a gaping mouth, rotting rags and green water weeds hanging from its body, long arms with clawed hands")
WY = ("a WYVERN: a vicious winged dragon-like predator with only two legs (no front legs), a long neck and long tail with a spiked tip, a dark "
      "olive-brown scaly body with a lighter tan belly, big bat-like wings with dark RED-BROWN membranes, small horns and a toothy snout; it is "
      "FLYING in the air, legs tucked under its body, no ground")
LE = ("a GIANT LEECH: a huge fat segmented worm, dark red-brown glistening ringed body with a wet sheen, a round sucker mouth ringed with small "
      "pale teeth at the front end, no legs and no eyes, as long as a wolf")
TO = ("a GIANT SWAMP TOAD: a huge fat warty toad, olive-green and brown mottled skin, a pale yellowish belly, big orange-gold eyes and a wide mouth, "
      "thick bent hind legs, as big as a large dog")
CREEP = {
    'forest_spirit': (SP_, 'war', "Slow creaking stride: frame 1 left root-leg forward, frame 2 passing, frame 3 right root-leg forward, frame 4 passing; the long arms swing.",
                      "Images 2 and 3 show the FOREST SPIRIT from our concept art (its portrait, and its large sprite with walk, attack and death frames): copy its design and colors.",
                      ['forest_spirit-face.png', 'forest_spirit-anim.png'], 'walking'),
    'drowner': (DR, 'gh', "Shambling walk: frame 1 left foot forward and right arm forward, frame 2 passing, frame 3 right foot forward and left arm forward, frame 4 passing; dragging feet, arms hanging low.",
                "Images 2 and 3 show the DROWNER from our concept art (its portrait and its sprite row): copy its design and colors.",
                ['drowner-face.png', 'drowner-anim.png'], 'walking'),
    'wyvern': (WY, 'dw', "Flying cycle: frame 1 wings raised high, frame 2 wings level, frame 3 wings swept down, frame 4 wings level again; the body glides forward, tail trailing behind.",
               "Images 2 and 3 show the WYVERN from our concept art (its portrait and its sprites): copy its design and colors.",
               ['wyvern-face.png', 'wyvern-anim.png'], 'flying'),
    'giant_leech': (LE, 'boar', "Crawling cycle: frame 1 body stretched long, frame 2 the front contracts and the middle humps up, frame 3 body bunched in a high hump, frame 4 the front stretches forward again; it moves like an inchworm.",
                    "Images 2 and 3 show the GIANT LEECH from our concept art (its portrait and its sprites): copy its design and colors.",
                    ['giant_leech-face.png', 'giant_leech-anim.png'], 'crawling'),
    'toad': (TO, 'boar', "Hopping cycle: frame 1 crouched low, frame 2 pushing off with the hind legs, frame 3 in the air with the hind legs stretched back, frame 4 landing on the front legs.",
             "Images 2 and 3 show the TOAD from our concept art (its portrait and its sprites): copy its design and colors.",
             ['toad-face.png', 'toad-anim.png'], 'hopping'),
}
VIEWS = {
    "S": "We see its face and front, its body foreshortened behind it.",
    "N": "We see only its back (and tail), the head hidden or seen from behind.",
    "NE": "We see its back and right side, moving up and to the right; the face is turned away.",
    "NW": "We see its back and left side, moving up and to the left; the face is turned away.",
}
for u, (desc, tm, gait, rtxt, refs, verb) in CREEP.items():
    for d in SIX:
        job(f'{u}-walk-{d}', walk_row(u.replace('_', ' '), d, desc, gait, tmpl='grey creature', refs_txt=rtxt, view=VIEWS.get(d, ''), verb=verb),
            ROW, [R + f't1-{tm}-{d}.png'] + [R + r for r in refs])
