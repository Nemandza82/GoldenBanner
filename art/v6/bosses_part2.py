# ---------------- bosses: attacks, casts and deaths ----------------
BATK = {
    'bone_abbot': ("skeletal undead abbot in a tattered grey-brown hooded robe with a dark red stole and mantle, bronze bell staff", "STAFF STRIKE", [
        "frame 1: he lifts the bell staff high with both bony hands, the bells swinging;",
        "frame 2: he swings the staff down hard toward the facing direction (halfway);",
        "frame 3: STRIKE: the spiked ring of the staff smashes down in front of him at full reach, his body leaning into the blow;",
        "frame 4: he pulls the staff back upright beside him."],
        "Image 2 is the concept art of the Bone Abbot.", ['bone_abbot-face.png'], "No glow, no motion lines."),
    'bog_mother': ("huge hunched swamp matriarch with branch antlers, white hair, fanged mouth, moss and mushrooms, belt of skulls, big clawed hands", "CLAW SWIPE", [
        "frame 1: she rears up and draws one huge clawed arm back, mouth gaping;",
        "frame 2: she lunges forward toward the facing direction, the arm swinging;",
        "frame 3: STRIKE: the clawed hand rakes down across in front of her at full reach;",
        "frame 4: she settles back, hunched, arms low."],
        "Image 2 is the concept art of the Bog Mother.", ['bog_mother-face.png'], "No blood, no slime splashes, no motion lines."),
    'three_headed_dragon': ("huge three-headed dragon with dark bronze-brown scales, pale belly, red-brown wings", "FIRE BREATH", [
        "frame 1: it rears up slightly, the three heads pulled back, throats glowing orange;",
        "frame 2: the three heads snap forward toward the facing direction, jaws opening;",
        "frame 3: the MIDDLE head breathes a burst of orange-yellow fire toward the facing direction (the flame touches the mouth and is about as long as the neck), the side heads roar;",
        "frame 4: the fire fades to a few embers at the mouths, the heads pull back."],
        "Image 2 is the concept art of the dragon, including its fire-breath frame.", ['dragon-anim.png'],
        "Feet planted, wings half spread. No smoke clouds, no long fire stream."),
}
BCAST = {
    'bone_abbot': ("RAISE DEAD ritual (feet planted, he does not walk)", [
        "frame 1: he plants the bell staff upright and lifts his free bony hand, the bells ringing;",
        "frame 2: he raises the staff high overhead, a faint pale green light starts on the spiked ring;",
        "frame 3: full cast: staff and free hand raised, the ring glows pale sickly green and a thin pale-green ring of light glows on the ground at his feet;",
        "frame 4: the light fades and he lowers the staff."],
        "The light stays small and touches him (thin ring at his feet, glow on the staff head); no rays, no skeletons, no floating particles."),
    'bog_mother': ("BIRTHING / SUMMONING ritual (feet planted, she does not walk)", [
        "frame 1: she hunches over, clutching her bloated belly with both clawed hands;",
        "frame 2: she throws her head back and spreads her arms, howling;",
        "frame 3: full cast: arms spread wide, mouth open, a small pool of bubbling dark green bog slime spreads on the ground at her feet;",
        "frame 4: she sinks back, hunched, the slime pool fading."],
        "The slime pool stays flat and small at her feet; no creatures, no splashes, no floating particles."),
}
BDEATH = {
    'bone_abbot': "frame 1: hit, he reels back, the bell staff tilting; frame 2: his bones buckle and he sinks to his knees; frame 3: he collapses forward, the robe crumpling; frame 4: only a heap of tattered robes, scattered bones and the skull lies on the ground, the bell staff beside it.",
    'bog_mother': "frame 1: hit, she shrieks and reels back, arms flailing; frame 2: she sinks heavily to her knees; frame 3: she collapses forward; frame 4: lying dead, a huge mound of moss, rags, mushrooms and mud, the antlers sticking up.",
    'three_headed_dragon': "frame 1: hit, all three heads rear up roaring in pain; frame 2: it staggers, the necks sagging, wings drooping; frame 3: it collapses onto its side; frame 4: lying dead on the ground, the three necks and heads limp, one wing spread flat.",
}
for u, (desc, what, frames, rtxt, refs, extra) in BATK.items():
    nm = u.replace('_', ' ')
    for d in FIVE:
        job(f'{u}-attack-{d}', act_row(nm, d, desc, frames, rtxt, 'walking', what, extra), ROW, [R + f't1-{u}-{d}.png'] + [R + r for r in refs])
    job(f'{u}-death', death2(nm, desc, BDEATH[u], rtxt), DTH, [R + f't2-{u}.png'] + [R + r for r in refs])
    if u in BCAST:
        cw, cf, cx = BCAST[u]
        for d in ['S', 'E']:
            job(f'{u}-cast-{d}', act_row(nm, d, desc, cf, rtxt, 'walking', cw, cx), ROW, [R + f't1-{u}-{d}.png'] + [R + r for r in refs])
