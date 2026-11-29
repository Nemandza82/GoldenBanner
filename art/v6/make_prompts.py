"""Prompts + jobs for the v6 units (knight, berserker, monk, swamp/forest/cave creeps, bosses).
JOBS[key] = {'aspect', 'refs'}; prompts are written to art/v6/prompts/<key>.txt by write_all()."""
import sys
sys.path.insert(0, 'art/v6')
from P import walk_row, act_row, death2, walk8, act5, DIRTXT
R = 'art/v6/refs/'
JOBS, TEXT = {}, {}
ROW, D8, D5, DTH = '21:9', '2:3', '4:5', '16:9'
SIX = ['S', 'SE', 'E', 'NE', 'N', 'NW']
FIVE = ['S', 'SE', 'E', 'NE', 'N']

def job(key, text, aspect, refs):
    JOBS[key] = {'aspect': aspect, 'refs': refs}; TEXT[key] = text

# ---------------- knight (mounted) ----------------
KN = ("a mounted KNIGHT: a man in polished steel plate armor with a steel helmet with an open visor and a tall RED PLUME, "
      "a dark red cape, a longsword in his right hand and a heater shield with a gold lion on red on his left arm, sitting upright "
      "in the saddle of a strong PALE GREY-WHITE WAR HORSE with a dark mane; the horse wears a long DEEP RED CAPARISON (horse cloth) "
      "with gold trim and a gold lion emblem, brown leather bridle and reins. Horse and rider are one sprite, the horse about 1.5 times "
      "as long as the rider is tall")
KN_REFS = "Images 2, 3 and 4 show the KNIGHT from our concept art (his mounted sprites, a side-view walk row, and his portrait): copy his design and colors exactly."
for d in SIX:
    job(f'knight-walk-{d}', walk_row('mounted knight', d, KN,
        "Walk cycle of the horse: frame 1 front-left and back-right legs forward, frame 2 passing, frame 3 front-right and back-left legs forward, frame 4 passing; the hooves clearly alternate. The rider bobs slightly.",
        tmpl="grey wolf", refs_txt=KN_REFS,
        view={"S": "We see the horse's head and chest coming toward us, the rider above it, foreshortened body behind.",
              "N": "We see the horse's hindquarters and tail and the rider's back with the red cape and plume.",
              "NE": "We see the horse's rump and right flank and the rider's back and cape.",
              "NW": "We see the horse's rump and left flank and the rider's back and cape."}.get(d, ""),
        verb="walking"), ROW, [R + f't1-dw-{d}.png', R + 'knight-anim.png', R + 'knight-turn.png', R + 'knight-face.png'])
for d in FIVE:
    job(f'knight-attack-{d}', act_row('mounted knight', d, 'steel plate knight with red plume and red cape on a pale grey war horse with a deep red caparison',
        "frame 1: the horse gathers itself, the knight raises his longsword high above his head;\n"
        "frame 2: the horse lunges forward (front legs off the ground in a short charge), the sword at the top of its swing;\n"
        "frame 3: STRIKE: the knight leans forward out of the saddle and slashes the sword down and forward toward the facing direction at full reach;\n"
        "frame 4: the horse lands, the sword follows through low, ready again.",
        "Image 2 is the concept art of the knight (sprites including his charge strike).", 'walking', 'CHARGE STRIKE'),
        ROW, [f'art/v6/refs/t1-knight-{d}.png', R + 'knight-anim.png'])
job('knight-death', death2('mounted knight', 'steel plate knight with red plume, pale grey horse with deep red caparison',
    "frame 1: hit, the horse rears up and the knight reels back; frame 2: the horse stumbles and falls to its knees, the knight slipping from the saddle; "
    "frame 3: the horse collapses on its side, the knight falls beside it; frame 4: horse and knight lying dead on the ground, sword dropped.",
    "Image 2 is the concept art of the knight."), DTH, [R + 't2-knight.png', R + 'knight-anim.png'])


# knight N retry: the first N row turned the horse to the right (NE)
job('knight-walk-N2', TEXT['knight-walk-N'].replace("We see the horse's hindquarters and tail and the rider's back with the red cape and plume.",
    "The horse walks STRAIGHT AWAY from the viewer, up the screen: we see its rump and tail exactly in the middle, its hind legs, "
    "and its head and neck are almost hidden behind the rider (only the ear tips show). The rider's back with the red cape and plume is centered above. "
    "Symmetric back view, NOT turned left or right, no side of the horse visible."), ROW, JOBS['knight-walk-N']['refs'])


# ---------------- berserker ----------------
BZ = ("a huge, heavily muscled BERSERKER warrior: long wild reddish-brown hair in thick braids and dreadlocks, a full beard, a red war-paint "
      "stripe across his eyes, bare scarred chest and arms with leather arm wraps, a big shaggy WHITE-GREY FUR MANTLE over his shoulders, a necklace "
      "of teeth and bones with a round bronze medallion, a tattered dark red and brown cloth kilt over leather belts, fur-trimmed boots, and a big "
      "single-bladed BATTLE AXE with a long wooden haft held in his right hand")
BZ_REFS = "Images 2, 3 and 4 show the BERSERKER from our concept art (his portrait, his large sprite with attack frames, and a turnaround row: front, three-quarter, side, back): copy his design and colors exactly."
job('berserker-walk', walk8('berserker', BZ,
    "Walking cycle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; legs clearly alternate, a heavy aggressive stride, shoulders hunched forward.",
    BZ_REFS, "Frames facing north show his back: braids and the fur mantle, the axe beside him; west and east are true side profiles. He is broad and stocky, the axe head hangs low by his knee."),
    D8, [R + 'layout-rogue8.png', R + 'berserker-face.png', R + 'berserker-anim.png', R + 'berserker-turn.png'])

# ---------------- monk ----------------
MK = ("an older MONK / PILGRIM with a grey-brown beard, a CREAM-WHITE hooded robe (hood up) reaching to his ankles with small RED CROSSES embroidered on it, "
      "a red cross on the front panel, a brown rope belt with a wooden rosary, brown sandals, a big rolled bedroll and leather pack on his back, and a tall "
      "WOODEN STAFF topped with a wooden CROSS (with small brass studs) held upright in his right hand (the cross reaches a little above his hood)")
MK_REFS = "Images 2, 3 and 4 show the MONK from our concept art (his portrait, his large sprite with fighting and prayer frames, and a turnaround row: front, three-quarter, side, back): copy his design and colors exactly."
job('monk-walk', walk8('monk', MK,
    "Walking cycle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; the sandals under the robe hem clearly alternate and the robe swings.",
    MK_REFS, "Frames facing north show his back: hood, the bedroll and pack, the cross staff beside him; west and east are true side profiles with the staff in front. The white is a warm dusty cream, not pure white."),
    D8, [R + 'layout-rogue8.png', R + 'monk-face.png', R + 'monk-anim.png', R + 'monk-turn.png'])


job('knight-attack-N2', TEXT['knight-attack-N'].replace("(never turn it to another direction, never mirror it):",
    "(never turn it to another direction, never mirror it). This is a STRAIGHT BACK VIEW exactly like image 1: the horse's rump and tail are centered at the bottom, "
    "the rider's back, red cape and plume centered above it, the horse's head hidden in front of him; the horse is NOT turned left or right and we never see its side:"),
    ROW, JOBS['knight-attack-N']['refs'])

BZD = "huge muscular berserker, wild reddish-brown braids, red war paint, white-grey fur mantle, dark red kilt, big single-bladed battle axe"
job('berserker-walk-NW', walk_row('berserker', 'NW', BZ,
    "Walking cycle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; legs clearly alternate, heavy aggressive stride.",
    refs_txt="Image 2 is our BERSERKER walking toward the NORTH-EAST (his back and right side): copy his design, colors, size and pixel style exactly; the new row is the same view turned the other way, toward the upper LEFT. Image 3 is his concept art.",
    view="We see his back with the fur mantle and braids and his LEFT side; his face is hidden, he walks up and to the left. The axe is in his right hand, on the far side."),
    ROW, [R + 't1-war-NW.png', R + 't1c-berserker-NE.png', R + 'berserker-anim.png'])
job('berserker-attack', act5('berserker', BZD,
    "frame 1: he raises the battle axe high over his head with BOTH hands, roaring, body coiled;\n"
    "frame 2: frenzied overhead chop: the axe comes down hard in front of him toward the facing direction;\n"
    "frame 3: he follows through low and immediately whips the axe back in a wide sideways swing at waist height;\n"
    "frame 4: the axe sweeps across to the other side, he leans into the swing, wild and off-balance.",
    "Image 2 is the berserker's concept art, including his axe attack frames.", "FRENZIED TWO-HANDED AXE ATTACK",
    "Both hands on the axe haft in every frame. No blood, no trails, no motion arcs."), D5, [R + 't5-berserker.png', R + 'berserker-anim.png'])
job('berserker-death', death2('berserker', BZD,
    "frame 1: hit, he staggers back roaring, axe still raised; frame 2: he drops to his knees, the axe slipping; frame 3: he falls forward; "
    "frame 4: lying dead face down on the ground, fur mantle spread, the axe beside him.", "Image 2 is his concept art."), DTH, [R + 't2-berserker.png', R + 'berserker-anim.png'])
MKD = "old monk in a cream-white hooded robe with small red crosses, rope belt, bedroll pack on his back, wooden cross staff"
job('monk-attack', act5('monk', MKD,
    "frame 1: feet planted wide, he grips the cross staff with both hands and pulls it back over his shoulder;\n"
    "frame 2: he swings the staff around in a fast arc;\n"
    "frame 3: STRIKE: the staff thrusts / sweeps forward toward the facing direction at full reach, his body leaning into the blow;\n"
    "frame 4: he pulls the staff back upright in front of him, guarding.",
    "Image 2 is the monk's concept art, including his fighting frames.", "STAFF STRIKE",
    "Both hands on the staff. No glow, no motion lines."), D5, [R + 't5-monk.png', R + 'monk-anim.png'])
job('monk-cast', act5('monk', MKD,
    "frame 1: he plants the cross staff upright beside him and bows his head, his free hand raised to his chest in prayer;\n"
    "frame 2: he kneels on one knee, still holding the staff, eyes closed, a faint warm golden light starts around him;\n"
    "frame 3: MEDITATION AURA: kneeling, a soft golden ring of light glows on the ground around him and a small golden cross of light shines just above his head;\n"
    "frame 4: the light fades and he rises back up, staff in hand.",
    "Image 2 is the monk's concept art, including his kneeling prayer frame with the holy light.", "PRAYER / MEDITATION AURA (a support spell, feet planted, he does not walk)",
    "The light stays small and soft and touches him (thin ring at his feet, small cross above the hood); no big halo, no rays, no floating particles."),
    D5, [R + 't5-monk.png', R + 'monk-anim.png'])
job('monk-death', death2('monk', MKD,
    "frame 1: hit, he reels back, the staff tilting; frame 2: he sinks to his knees in prayer; frame 3: he falls onto his side; "
    "frame 4: lying dead on the ground, the cross staff beside him.", "Image 2 is his concept art."), DTH, [R + 't2-monk.png', R + 'monk-anim.png'])

# monk attack: the 5-row sheet turned every strike frame into an east lunge -> one row per direction
for d in FIVE:
    job(f'monk-attack-{d}', act_row('monk', d, MKD, [
        "frame 1: feet planted, he grips the cross staff with both hands and raises it high over his head;",
        "frame 2: he brings the staff down in a hard overhead blow toward the facing direction (halfway down);",
        "frame 3: STRIKE: the staff end hits forward and down at full reach in the facing direction, his body leaning into the blow;",
        "frame 4: he pulls the staff back upright in front of him, guarding."],
        "Image 2 is the monk's concept art, including his fighting frames.", 'walking', 'STAFF STRIKE',
        "His body, face (or back) and feet keep exactly the facing of image 1 in all 4 frames; only his arms and the staff move. No glow, no swoosh arcs."),
        ROW, [R + f't1-monk-{d}.png', R + 'monk-anim.png'])
exec(open('art/v6/creeps_part.py', encoding='utf-8').read())
exec(open('art/v6/creeps_part2.py', encoding='utf-8').read())
exec(open('art/v6/bosses_part.py', encoding='utf-8').read())
exec(open('art/v6/bosses_part2.py', encoding='utf-8').read())
#INSERT
def _unused(): pass
def write_all():
    import os
    os.makedirs('art/v6/prompts', exist_ok=True)
    for k, t in TEXT.items():
        open(f'art/v6/prompts/{k}.txt', 'w', encoding='utf-8').write(t.replace('\n\n\n', '\n\n'))

if __name__ == '__main__':
    write_all(); print(len(JOBS), 'jobs')
