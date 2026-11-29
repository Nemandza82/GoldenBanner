"""v7 (2026-11-29): rows redone because their facing did not match the direction label (attack rows that turn sideways,
front/back bow shots, Bone Abbot NE/NW walk). One row of 4 frames per job.
Templates: art/v7/refs/t-<unit>-<dir>.png = colour walk row of that unit/direction (art/v6/layout.py --color),
g-*.png = grey facing-only templates from another unit.
Run: python art/v7/gen.py <key|glob> ... [--force]"""
import sys
sys.path.insert(0, 'art/v6')
from P import DIRTXT, TAIL

R = 'art/v7/refs/'
JOBS = {}
ROW = '21:9'


def act(key, name, d, what, desc, frames, refs_txt, refs, extra='', tmpl=None):
    t = f"""Image 1 is one row of 4 frames of our {name} walking, facing {DIRTXT[d]} (label on the left). Use it for the facing direction, camera angle, design, colors and size.
{refs_txt}

Draw ONE row of 4 frames: the {name}'s {what}, facing {DIRTXT[d]} in EVERY frame, exactly the facing and camera angle of image 1 (never turn it to another direction, never mirror it, never show a side profile):
{chr(10).join(frames)}
{extra}
Same {name}, same size, design and colors as image 1 ({desc}). Keep its exact pixel-art style, palette, outline and pixel size. Every sprite fully opaque and drawn once (no ghost copies, no motion trails).
{TAIL.format(n=4)}"""
    JOBS[key] = {'text': t, 'refs': [tmpl or R + f't-{key.split("-")[0]}-{d}.png'] + refs, 'aspect': ROW}


# ---------------- archers ----------------
RG = 'hooded woman ranger: moss-green hooded cloak, dark brown leather armor, quiver of arrows on her back, wooden longbow'
RG_REF = ['art/v4/refs/ranger-anim.png']
RG_TXT = 'Image 2 is the concept art of the ranger, including her bow-shooting frames.'
BA = 'bandit archer with an olive-green hood, dark red tunic, brown leather jerkin, quiver on his back, wooden longbow'
BA_REF = ['art/v6/refs/bandit_archer-anim.png']
BA_TXT = 'Image 2 is the concept art of the bandit archer, including his shooting frames.'

SHOT_S = [
    "frame 1: feet planted, square to the viewer, the bow held upright in front of the belly, nocking an arrow;",
    "frame 2: the bow is raised and pushed straight TOWARD THE VIEWER at chest height while the string is drawn: the bow arm points at us, so it looks very short (foreshortened, the fist is in the middle of the chest);",
    "frame 3: FULL DRAW aimed straight AT THE VIEWER: the bow stands vertical in the CENTER of the body, in front of the chest and chin; the bow-hand fist is in the middle; the drawing hand is at the cheek with that ELBOW raised out to the side at shoulder height; the arrow is seen head-on as a small bright point between the fist and the face;",
    "frame 4: release: the arrow is gone, the string is straight, the bow still vertical in front of the body, the drawing hand flicks back past the ear.",
]
SHOT_S_X = ("This is a shot AT THE CAMERA: the bow is never held out to the left or right side and the arrow never points left or right. "
            "Both shoulders and the whole face (behind the bow) stay visible, the body stays square to the viewer like image 1.")
SHOT_N = [
    "frame 1: feet planted, back to the viewer, the bow raised in front of the body (hidden), nocking an arrow;",
    "frame 2: drawing: both elbows rise, the bow (only its upper and lower tips show above the head and below the hip) points straight AWAY from the viewer;",
    "frame 3: FULL DRAW aimed straight away from the viewer, up the screen: we see the back, the bow stands vertical in the CENTER in front of the body (its tips stick out above the head and below), the drawing elbow sticks out to the side at shoulder height;",
    "frame 4: release: the drawing hand flicks back beside the head, the bow still centered in front of the body.",
]
SHOT_N_X = ("This is a shot straight AWAY from the camera: the bow is never held out to the left or right side and the arrow never points left or right. "
            "Symmetric back view like image 1: hood, cloak and quiver centered, no face.")


def shot_diag(d, aim):
    return [
        f"frame 1: feet planted, nocking an arrow, the bow held low in front;",
        f"frame 2: raises the bow and starts drawing, the bow arm reaching toward the {aim};",
        f"frame 3: FULL DRAW aimed toward the {aim}: the bow arm extended toward the {aim}, the arrow points toward the {aim}, the drawing hand at the cheek;",
        f"frame 4: release: the arrow is gone, the string straight, the bow arm still extended toward the {aim}.",
    ]


act('ranger-attack-S', 'ranger', 'S', 'BOW SHOT', RG, SHOT_S, RG_TXT, RG_REF, SHOT_S_X)
act('ranger-attack-SE', 'ranger', 'SE', 'BOW SHOT', RG, shot_diag('SE', 'LOWER RIGHT (toward the viewer and to the right)'), RG_TXT, RG_REF,
    "Three-quarter FRONT view like image 1: we see her face and chest turned to the lower right; the bow arm points down-right toward the viewer's right, slightly foreshortened. Not a side profile.")
act('ranger-attack-N', 'ranger', 'N', 'BOW SHOT', RG, SHOT_N, RG_TXT, RG_REF, SHOT_N_X)
act('ranger-attack-NW', 'ranger', 'NW', 'BOW SHOT', RG, shot_diag('NW', 'UPPER LEFT (away from the viewer and to the left)'), RG_TXT, RG_REF,
    "Three-quarter BACK view like image 1: we see her back, cloak and quiver and her left side, no face; the bow arm reaches up-left and away from us, partly hidden, the bow foreshortened. Not a side profile.")
act('bandit_archer-attack-S', 'bandit archer', 'S', 'BOW SHOT', BA, SHOT_S, BA_TXT, BA_REF, SHOT_S_X)
act('bandit_archer-attack-SE', 'bandit archer', 'SE', 'BOW SHOT', BA, shot_diag('SE', 'LOWER RIGHT (toward the viewer and to the right)'), BA_TXT, BA_REF,
    "Three-quarter FRONT view like image 1: we see his face and chest turned to the lower right; the bow arm points down-right toward the viewer's right, slightly foreshortened. Not a side profile.")
act('bandit_archer-attack-NE', 'bandit archer', 'NE', 'BOW SHOT', BA, shot_diag('NE', 'UPPER RIGHT (away from the viewer and to the right)'), BA_TXT, BA_REF,
    "Three-quarter BACK view like image 1 in all 4 frames: we see his back, hood and quiver and his right side, never his face or chest; the bow arm reaches up-right and away from us, the bow foreshortened.")
act('bandit_archer-attack-N', 'bandit archer', 'N', 'BOW SHOT', BA, SHOT_N, BA_TXT, BA_REF, SHOT_N_X)

# ---------------- Bone Abbot ----------------
AB = ("skeletal undead abbot, grinning skull in a tattered grey-brown hood, long ragged grey-brown robes, dark red stole and dark red mantle "
      "over the shoulders, bone rosary, tall dark bronze staff topped with a spiked sun-wheel ring hung with small bronze bells")
AB_LONG = ("the BONE ABBOT, an undead skeletal abbot (a boss, tall and imposing): a skull face deep in a tattered grey-brown hood, long ragged grey-brown "
           "robes with a torn hem, a DARK RED mantle over the shoulders, a belt with pouches, bony hands and bare bony feet, and a tall dark BRONZE STAFF "
           "topped with a spiked ring (a sun-wheel) with small bronze BELLS hanging from it")
WALK = ("Slow solemn walk: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; the feet and the tattered robe hem "
        "clearly alternate, the staff moves with him. No two frames identical.")
for d, tm, side, staff in [
    ('NE', 'g-pri-NE.png', 'RIGHT', 'held upright in his right hand, on the RIGHT side of the picture'),
    ('NW', 'g-pri-NW.png', 'LEFT', 'held upright in his left hand, on the LEFT side of the picture (like the staff in image 1)'),
]:
    JOBS[f'bone_abbot-walk-{d}'] = {'aspect': ROW, 'refs': [R + tm, 'art/v6/bone_abbot-walk-NE3.png' if d == 'NE' else R + 'abbot-NE3-flip.png',
                                                             'art/v6/refs/bone_abbot-turn.png', 'art/v6/refs/bone_abbot-detail.png'],
        'text': f"""Image 1 is one row of 4 frames of a grey robed figure with a staff walking, facing {DIRTXT[d]} (label on the left). Use it ONLY for the facing direction, camera angle, pose and spacing; ignore its colors and design.
Image 2 is our BONE ABBOT seen from behind (back three-quarter view): copy his exact design, colors, size and pixel style from it. Images 3 and 4 are his concept art (turnaround row and details).

Draw ONE row of 4 frames: the bone abbot walking, facing {DIRTXT[d]} in EVERY frame, exactly the facing and camera angle of image 1: he walks up the screen and to the {side}.
{AB_LONG}, the staff {staff}.
{WALK}
Back three-quarter view exactly like image 1: we see his BACK (dark red mantle over the shoulders, the hood from behind) and a little of his {side.lower()} side; his skull face is hidden, no front of the robe.
Same bone abbot, same size and colors in all 4 frames. Pixel-art style, dark outline and pixel size of image 2, muted dark-medieval colors.
{TAIL.format(n=4)}"""}

STRIKE = [
    "frame 1: he lifts the bell staff high above his head with both bony hands, the bells swinging;",
    "frame 2: he swings the staff down hard toward the facing direction (halfway down);",
    "frame 3: STRIKE: the spiked ring of the staff smashes down on the ground in front of him at full reach, his body leaning into the blow;",
    "frame 4: he pulls the staff back upright beside him.",
]
act('bone_abbot-attack-N', 'bone abbot', 'N', 'STAFF STRIKE', AB, STRIKE, 'Image 2 is the concept art of the Bone Abbot.', ['art/v6/refs/bone_abbot-turn.png'],
    "Symmetric BACK view like image 1 in all 4 frames: the staff is raised and brought down straight in front of him, AWAY from the viewer (up the screen), "
    "so in frame 3 the staff head is ABOVE his hood or hidden in front of him, never out to the left or right side. He never turns sideways, no face. No glow, no motion lines.")
# NW attack: template = the new NW walk (made after bone_abbot-walk-NW is accepted)
act('bone_abbot-attack-NW', 'bone abbot', 'NW', 'STAFF STRIKE', AB, STRIKE, 'Image 2 is the Bone Abbot striking toward the upper right (NE): same motion, but turned the other way, toward the upper LEFT.',
    ['art/v6/bone_abbot-attack-NE.png'],
    "Three-quarter BACK view like image 1 in all 4 frames: his back, dark red mantle and left side, no face; the staff comes down toward the UPPER LEFT. No glow, no motion lines.",
    tmpl=R + 't-bone_abbot-NW.png')

# ---------------- knight, mage ----------------
act('knight-attack-N', 'mounted knight', 'N', 'CHARGE STRIKE',
    'steel plate knight with red plume and red cape on a pale grey war horse with a deep red caparison', [
        "frame 1: the horse gathers itself, the knight raises his longsword high above his head (sword points up, centered above the plume);",
        "frame 2: the horse surges forward away from us (hind legs pushing), the sword at the top of its swing behind his head;",
        "frame 3: STRIKE: the knight leans forward over the horse's neck and slashes the sword down in front of him, away from the viewer (the blade mostly hidden in front of the horse's head, only the hilt and his raised arm show);",
        "frame 4: the horse settles, the knight straightens up, the sword lowered at his right side.",
    ], 'Image 2 is the concept art of the knight.', ['art/v6/refs/knight-anim.png'],
    "STRAIGHT BACK VIEW in all 4 frames exactly like image 1: the horse's rump and tail centered at the bottom, the rider's back, red cape and plume centered above it. "
    "The horse is NOT turned left or right and we never see its side or the rider's face.")
act('mage-attack-S', 'mage', 'S', 'FIRE BOLT CAST',
    'old hooded wizard in a deep purple robe with gold trim, long grey beard, wooden staff with a gold claw head and a small violet orb', [
        "frame 1: feet planted wide, facing us, staff upright in his left hand, his free right hand pulled back to his chest;",
        "frame 2: a small orange flame gathers in his right palm in front of his chest;",
        "frame 3: he thrusts the hand straight forward TOWARD THE VIEWER: the arm is foreshortened, the open palm with the small fireball is in front of his body, in the middle of the picture, just below his beard;",
        "frame 4: follow-through: the palm still pushed toward the viewer, empty (the bolt is gone), a tiny wisp of flame at his fingers.",
    ], 'Image 2 is the concept art of the mage, including his casting frames.', ['art/v5/refs/mage-anim.png'],
    "He casts AT THE CAMERA: the casting hand and the flame stay in front of his body, centered, never held out to the left or right side. "
    "Square front view like image 1. Flames stay small and touching his hand (no flying bolts, no big glow).")

# ---------------- beasts ----------------
WK = 'dark charcoal-grey wolf with a purple-grey sheen, huge spiky mane, pale chest, amber eyes, jagged golden crown'
WK_REF = ['art/v5/refs/wolf_king-face.png']
BITE_N = [
    "frame 1: crouches low on bent legs, head down, mane bristling;",
    "frame 2: lunges forward AWAY from the viewer: the hind legs push off, the front paws lift a little, the head and crown stretch forward beyond the shoulders (up the screen);",
    "frame 3: full stretch: front paws slam down far ahead, the head reaches forward and down biting (only the back of the head and the crown show above the mane);",
    "frame 4: pulls back into the crouch.",
]
BITE_N_X = ("Symmetric BACK view in all 4 frames like image 1: we see the rump, tail, back and mane, centered; never the face, never a side profile, "
            "the body is never turned left or right and never rears up on the hind legs.")
act('wolf_king-attack-N', 'Wolf King', 'N', 'MAULING BITE', WK, BITE_N, 'Image 2 is the concept art of the Wolf King.', WK_REF, BITE_N_X)
BITE_NE = [
    "frame 1: crouches low on bent legs, head down, mane bristling;",
    "frame 2: lunges toward the upper right, away from the viewer: hind legs push off, the head stretches forward toward the upper right;",
    "frame 3: full stretch toward the upper right: front paws reach far ahead, jaws bite (we see the back of the head, a bit of the jaw from behind);",
    "frame 4: pulls back into the crouch.",
]
BITE_NE_X = ("Three-quarter BACK view in all 4 frames like image 1: we see the rump, back and right flank, the head pointing up-right away from us; "
             "never the face or chest, never a flat side profile, it never rears up on its hind legs.")
act('wolf_king-attack-NE', 'Wolf King', 'NE', 'MAULING BITE', WK, BITE_NE, 'Image 2 is the concept art of the Wolf King.', WK_REF, BITE_NE_X)
act('dire_wolf-attack-N', 'dire wolf', 'N', 'BITE', 'huge pale grey-white wolf with a shaggy mane and dark grey back', BITE_N,
    'Image 2 is the dire wolf biting in side view: use it only for the motion.', ['art/v5/refs/dire_wolf-attack-E-row.png'], BITE_N_X)
BO = 'huge dark brown wild boar with a bristly black mane along the back and long curved ivory tusks'
BO_REF = ['art/v5/refs/wild_boar-sprites.png']
GORE = [
    "frame 1: lowers its head, front hooves scraping, tusks forward;",
    "frame 2: charges forward a step, head low;",
    "frame 3: GORE: jerks the head up and forward, tusks slashing upward at full reach;",
    "frame 4: lands back on all four hooves, head low again.",
]
act('wild_boar-attack-N', 'wild boar', 'N', 'TUSK GORE', BO, GORE, 'Image 2 is the concept art of the wild boar.', BO_REF,
    "Symmetric BACK view in all 4 frames like image 1: rump and tail centered, the bristly back; the head is hidden in front of the body (only the tusk tips may show on both sides); "
    "never a side profile, never turned left or right, it never rears up.")
act('wild_boar-attack-NE', 'wild boar', 'NE', 'TUSK GORE', BO, GORE, 'Image 2 is the concept art of the wild boar.', BO_REF,
    "Three-quarter BACK view in all 4 frames like image 1: we see the rump, back and right flank, the head pointing up-right away from us, partly hidden; "
    "never a flat side profile, never the face.")
act('wild_boar-attack-SE', 'wild boar', 'SE', 'TUSK GORE', BO, GORE, 'Image 2 is the concept art of the wild boar.', BO_REF,
    "Three-quarter FRONT view in all 4 frames like image 1: the head and tusks come toward the lower right, toward the viewer, the body foreshortened behind; "
    "never a flat side profile.")

# ---------------- other creeps / heroes ----------------
DR = 'hunched drowned corpse with grey-green wet skin, long stringy black hair, rags and weeds, clawed hands'
CLAW = [
    "frame 1: it rears up, both clawed arms raised high;",
    "frame 2: it lunges forward toward the facing direction, arms reaching out to grab;",
    "frame 3: it rakes both claws down in front of it at full reach;",
    "frame 4: it pulls back hunched, arms low.",
]
act('drowner-attack-S', 'drowner', 'S', 'CLAW ATTACK', DR, CLAW, 'Image 2 is the concept art of the drowner.', ['art/v6/refs/drowner-anim.png'],
    "Square FRONT view in all 4 frames like image 1: it lunges straight TOWARD THE VIEWER, both arms reaching at us (foreshortened), face and chest visible; never turned left or right, no side profile.")
act('drowner-attack-N', 'drowner', 'N', 'CLAW ATTACK', DR, CLAW, 'Image 2 is the concept art of the drowner.', ['art/v6/refs/drowner-anim.png'],
    "Symmetric BACK view in all 4 frames like image 1: it lunges straight AWAY from the viewer, the arms reach forward up the screen (partly hidden by its body); "
    "we see the back of its head with the stringy hair; never turned left or right, no side profile, no face.")
act('drowner-attack-NE', 'drowner', 'NE', 'CLAW ATTACK', DR, CLAW, 'Image 2 is the concept art of the drowner.', ['art/v6/refs/drowner-anim.png'],
    "Three-quarter BACK view in all 4 frames like image 1: its back, hair and right side, the arms reach up-right away from us; no face, no flat side profile.")
WY = 'flying wyvern with dark olive-brown scales and red-brown bat wings'
BREATH = [
    "frame 1: it pulls its head back on the long neck, wings spread wide, chest swelling;",
    "frame 2: the head snaps forward toward the facing direction, jaws opening, a small orange glow in its mouth;",
    "frame 3: it breathes a SHORT burst of orange-yellow fire from its open mouth toward the facing direction (the flame touches the mouth, about as long as its head);",
    "frame 4: the fire fades to a few embers at the mouth, wings beating down.",
]
act('wyvern-attack-S', 'wyvern', 'S', 'FIRE BREATH', WY, BREATH, 'Image 2 is the concept art of the wyvern.', ['art/v6/refs/wyvern-anim.png'],
    "Square FRONT view in all 4 frames like image 1: wings spread symmetrically, the head points straight AT THE VIEWER and the fire blasts toward the camera "
    "(a round fireball in front of its chest, under the face), never turned to the left or right. It stays airborne, legs tucked.")
act('wyvern-attack-NE', 'wyvern', 'NE', 'FIRE BREATH', WY, BREATH, 'Image 2 is the concept art of the wyvern.', ['art/v6/refs/wyvern-anim.png'],
    "Three-quarter BACK view in all 4 frames like image 1: we see its back, wings and tail, flying up-right away from us; the head and the fire point to the UPPER RIGHT. "
    "Never turned toward the upper left, never the belly. It stays airborne.")
act('monk-attack-N', 'monk', 'N', 'STAFF STRIKE',
    'old monk in a cream-white hooded robe with small red crosses, rope belt, big bedroll pack on his back, wooden cross staff', [
        "frame 1: feet planted, he grips the cross staff with both hands and raises it high over his head;",
        "frame 2: he brings the staff down in a hard overhead blow, away from the viewer (halfway down);",
        "frame 3: STRIKE: the staff end hits down in front of him at full reach, away from the viewer (mostly hidden by his body, the cross head above his hood);",
        "frame 4: he pulls the staff back upright beside him, guarding.",
    ], "Image 2 is the monk's concept art.", ['art/v6/refs/monk-anim.png'],
    "Symmetric BACK view in all 4 frames like image 1: hood and bedroll pack centered; the staff moves straight up and down in front of him, never swung out to the left or right; never a side profile, no face.")
act('bog_mother-attack-N', 'Bog Mother', 'N', 'CLAW SWIPE',
    'huge mossy swamp matriarch, hunched, mossy mantle with orange mushrooms, antler branches, grey hair, long clawed arms, rags', [
        "frame 1: she rises up, both long clawed arms lifted to the sides;",
        "frame 2: she lunges forward away from the viewer, arms swinging forward;",
        "frame 3: she rakes both claws down in front of her at full reach (arms partly hidden by her body);",
        "frame 4: she pulls back, hunched, arms low.",
    ], 'Image 2 is the concept art of the Bog Mother.', ['art/v6/refs/bog_mother-turn.png'],
    "Symmetric BACK view in all 4 frames like image 1: mossy mantle with mushrooms and antlers centered; never turned left or right, no face, no side profile.")

TEXT = {k: v['text'] for k, v in JOBS.items()}


def write_all():
    import os
    os.makedirs('art/v7/prompts', exist_ok=True)
    for k, v in JOBS.items():
        open(f'art/v7/prompts/{k}.txt', 'w', encoding='utf-8').write(v['text'])


if __name__ == '__main__':
    write_all(); print(len(JOBS), 'jobs')

# ---- retries ----
for u, nm, desc, rtxt, refs in [('ranger', 'ranger', RG, RG_TXT, RG_REF), ('bandit_archer', 'bandit archer', BA, BA_TXT, BA_REF)]:
    act(f'{u}-attack-N2', nm, 'N', 'BOW SHOT', desc, SHOT_N,
        rtxt + f' Image 3 shows our {nm} doing this exact shot seen from the FRONT (aimed at the camera): draw the SAME shot seen from BEHIND, aimed straight away from the camera.',
        refs + [f'art/v7/{u}-attack-S.png'],
        SHOT_N_X + " In frames 2-4 the bow is a vertical line in the MIDDLE, hidden behind the head and back except its two tips; nothing sticks out sideways except the drawing elbow.",
        tmpl=R + f't-{u}-N.png')
act('bandit_archer-attack-NE2', 'bandit archer', 'NE', 'BOW SHOT', BA, shot_diag('NE', 'UPPER RIGHT (away from the viewer and to the right)'),
    BA_TXT + ' Image 3 is a grey pose guide: an archer shooting toward the upper right seen from behind; copy its back three-quarter pose and camera angle exactly (not its colors).',
    BA_REF + [R + 'pose-ranger-attack-NE.png'],
    "Three-quarter BACK view in all 4 frames like images 1 and 3: we see his back, hood and quiver and his right shoulder; NEVER his face, chest, belt or the front of his tunic.",
    tmpl=R + 't-bandit_archer-NE.png')


def pose(key, name, d, what, desc, guide, design, refs_txt, frames, extra):
    """Image 1 = grey pose guide (exact pose per frame), image 2 = colour walk row of the unit (design)."""
    t = f"""Image 1 is a grey POSE GUIDE: one row of 4 frames of an archer doing the {what}, facing {DIRTXT[d]}. Copy its pose, facing, camera angle and the position of the bow and arms in each frame EXACTLY; ignore its grey colors and design.
Image 2 is our {name} walking in the same facing direction: copy his exact design, colors, size and pixel style from it. {refs_txt}

Draw ONE row of 4 frames: the {name} in the 4 poses of image 1, facing {DIRTXT[d]} in EVERY frame:
{chr(10).join(frames)}
{extra}
Same {name} in all 4 frames ({desc}). Every sprite fully opaque and drawn once.
{TAIL.format(n=4)}"""
    JOBS[key] = {'text': t, 'refs': [guide, design] + BA_REF, 'aspect': ROW}


pose('bandit_archer-attack-N3', 'bandit archer', 'N', 'BOW SHOT', BA, R + 'pose-ranger-attack-N.png', R + 't-bandit_archer-N.png',
     'Image 3 is his concept art.', SHOT_N, SHOT_N_X)
pose('bandit_archer-attack-NE3', 'bandit archer', 'NE', 'BOW SHOT', BA, R + 'pose-ranger-attack-NE.png', R + 't-bandit_archer-NE.png',
     'Image 3 is his concept art.', shot_diag('NE', 'UPPER RIGHT (away from the viewer and to the right)'),
     "Three-quarter BACK view in all 4 frames exactly like image 1: his back, hood and quiver and his right shoulder; NEVER his face, chest, belt or the front of his tunic.")

JOBS['bone_abbot-walk-NW2'] = {'aspect': ROW, 'refs': [R + 'abbot-NW-pair.png', 'art/v6/refs/bone_abbot-turn.png', 'art/v6/refs/bone_abbot-detail.png'],
    'text': f"""Image 1 shows two frames of our BONE ABBOT walking toward the NORTH-WEST, away from the viewer toward the upper LEFT (three-quarter back view: we see his back, the dark red mantle and his left side; his face is hidden; the bell staff is in his left hand on the LEFT side of the picture). Copy this exact facing, camera angle, design, colors, size and pixel style.
Images 2 and 3 are his concept art.

Draw ONE row of 4 frames: the bone abbot walking toward the upper LEFT exactly like image 1, in EVERY frame (never turn him toward the upper right, never show his face):
{AB_LONG}, the staff held upright in his left hand on the LEFT side of the picture, in every frame.
{WALK}
Same bone abbot, same size and colors in all 4 frames.
{TAIL.format(n=4)}"""}
act('wolf_king-attack-N2', 'Wolf King', 'N', 'MAULING BITE', WK, BITE_N,
    'Image 2 is the concept art of the Wolf King. Image 3 is a grey motion guide: a wolf doing this bite from behind (use its frames 1, 3 and 4 poses; in frame 2 it must NOT turn sideways).',
    WK_REF + [R + 'pose-dw-N.png'], BITE_N_X)
act('wild_boar-attack-NE2', 'wild boar', 'NE', 'TUSK GORE', BO, GORE, 'Image 2 is the concept art of the wild boar.', BO_REF,
    "Three-quarter BACK view in all 4 frames exactly like image 1: we see the rump, the bristly back and the right flank; the head points to the UPPER RIGHT, away from us, mostly hidden behind the shoulders (only an ear and a tusk tip show). "
    "Not a side profile: the rump is closer to the viewer than the head. Draw exactly ONE row of 4 boars.")
act('wolf-attack-N', 'grey wolf', 'N', 'BITE', 'grey wolf with dark grey back, pale tan legs and belly, bushy tail', BITE_N,
    'Image 2 is a grey motion guide: a bigger wolf doing this bite from behind (copy the poses of its frames 1, 3 and 4; in frame 2 it must NOT turn sideways).',
    [R + 'pose-dw-N.png'], BITE_N_X)

DG = 'huge three-headed dragon with dark brown-bronze scales, three horned heads on long necks, big red-brown bat wings, a long spiked tail'
NE_DG = ("Three-quarter BACK view toward the UPPER RIGHT in all 4 frames exactly like image 1: we see its back, both wing roots, the spiked spine and the "
         "rump and tail closest to us at the lower left; the three necks reach up and to the RIGHT, away from us, heads seen from behind. "
         "Never a side profile, never the chest or belly, never turned toward the left.")
JOBS['three_headed_dragon-walk-NE'] = {'aspect': ROW, 'refs': [R + 'dragon-NE-tmpl.png', 'art/v6/refs/dragon-anim.png'],
    'text': f"""Image 1 is one row of 4 frames of our THREE-HEADED DRAGON walking toward the NORTH-EAST, away from the viewer toward the upper RIGHT. Use it for the facing direction, camera angle, design, colors and size.
Image 2 is its concept art.

Draw ONE row of 4 frames: the dragon walking toward the upper RIGHT, a heavy four-legged walk: frame 1 front-left and back-right legs forward, frame 2 passing, frame 3 front-right and back-left legs forward, frame 4 passing; the feet clearly alternate, wings folded half open.
{NE_DG}
Same dragon in all 4 frames ({DG}), same size, colors and pixel style as image 1, no two frames identical.
{TAIL.format(n=4)}"""}
act('three_headed_dragon-attack-NE', 'three-headed dragon', 'NE', 'FIRE BREATH', DG, [
    "frame 1: the three necks rear back, wings half open, chest swelling;",
    "frame 2: the middle head snaps forward toward the upper right, jaws opening, an orange glow in its mouth;",
    "frame 3: the middle head breathes a SHORT burst of orange-yellow fire toward the upper right, away from the viewer (the flame touches the mouth and is about as long as the head);",
    "frame 4: the fire fades to a few embers, the necks pull back.",
], 'Image 2 is the concept art of the dragon.', ['art/v6/refs/dragon-anim.png'], NE_DG, tmpl=R + 'dragon-NE-tmpl.png')
act('bone_abbot-attack-NW2', 'bone abbot', 'NW', 'STAFF STRIKE', AB, [
    "frame 1: he lifts the bell staff high above his head with both bony hands, the bells swinging;",
    "frame 2: he swings the staff forward and down toward the UPPER LEFT (halfway down, the staff head to the LEFT of his hood);",
    "frame 3: STRIKE: the spiked ring of the staff smashes down on the ground at the LEFT, in front of him, at full reach, his body leaning to the left into the blow;",
    "frame 4: he pulls the staff back upright on the left side of his body, like image 1.",
], 'Image 2 is our bone abbot doing this strike toward the upper RIGHT; draw the same strike turned the other way, toward the upper LEFT.',
    ['art/v6/bone_abbot-attack-NE.png'],
    "Three-quarter BACK view toward the UPPER LEFT in all 4 frames exactly like image 1: we see his back, dark red mantle and his LEFT side; his hood points to the upper LEFT; "
    "the staff head and the blow go to the LEFT side of the picture, never to the right. No glow, no motion lines.",
    tmpl=R + 't-bone_abbot-NW.png')
JOBS['bone_abbot-walk-NE2'] = {'aspect': ROW, 'refs': [R + 'abbot-NE-pair.png', 'art/v6/refs/bone_abbot-turn.png', 'art/v6/refs/bone_abbot-detail.png'],
    'text': JOBS['bone_abbot-walk-NW2']['text'].replace('NORTH-WEST', 'NORTH-EAST').replace('upper LEFT', 'upper RIGHT').replace('his left side', 'his right side')
        .replace('left hand on the LEFT side', 'right hand on the RIGHT side').replace('toward the upper right', 'toward the upper left')}
