# ---------------- creeps: attacks and deaths (one row per direction) ----------------
ATK = {
    'bandit_archer': ("bandit archer with an olive-green hood, brown leather jerkin, quiver, wooden longbow", "BOW SHOT", [
        "frame 1: he plants his feet, raises the longbow toward the facing direction and nocks an arrow from the quiver;",
        "frame 2: he draws the bowstring back toward his cheek, the arrow pointing in the facing direction;",
        "frame 3: full draw, aiming straight in the facing direction, bow arm extended;",
        "frame 4: release: the string snaps forward, the arrow is gone, his bow arm still extended."],
        "Image 2 is the concept art of the bandit archer, including his shooting frames.", ['bandit_archer-anim.png'],
        "The bow and arrow point in the row's facing direction (for SOUTH toward the viewer, for NORTH away from the viewer). No flying arrows, no motion lines."),
    'bog_hag': ("hunched bog witch in a ragged mossy brown-olive hooded cloak, grey hair, skull-topped crooked staff", "CURSE CAST", [
        "frame 1: she raises the skull staff and pulls her free clawed hand back;",
        "frame 2: a small sickly green glow gathers in her clawed hand;",
        "frame 3: she thrusts the clawed hand toward the facing direction, a small green-black orb of curse magic sits in her palm, about to leave;",
        "frame 4: follow-through: arm extended, hand empty, a tiny green wisp at her fingers."],
        "Image 2 is the concept art of the bog hag, including her green curse spell frame.", ['bog_hag-anim.png'],
        "The magic stays small and touches her hand (no flying bolts, no big glow, no particles)."),
    'forest_spirit': ("bark and moss forest spirit with big branch antlers and glowing green eyes", "MAGIC BOLT CAST", [
        "frame 1: it draws one long twig arm back, a faint green light gathers in the twig fingers;",
        "frame 2: the green light grows into a small glowing green orb of leaves and light in its hand;",
        "frame 3: it thrusts the arm toward the facing direction, the small green orb at its fingertips, about to leave;",
        "frame 4: follow-through: arm extended, hand empty, a few tiny green sparks at its fingers."],
        "Image 2 is the concept art of the forest spirit, including its green magic attack frame.", ['forest_spirit-anim.png'],
        "The magic stays small and touches its hand (no flying bolts, no big glow, no particles)."),
    'drowner': ("hunched drowned corpse with grey-green wet skin, long stringy black hair, rags and weeds, clawed hands", "CLAW ATTACK", [
        "frame 1: it rears up, both clawed arms raised high, mouth gaping;",
        "frame 2: it lunges forward toward the facing direction, arms reaching out to grab;",
        "frame 3: it rakes both claws down in front of it at full reach;",
        "frame 4: it pulls back hunched, arms low, ready to lunge again."],
        "Image 2 is the concept art of the drowner.", ['drowner-anim.png'], "No water splashes, no blood, no motion lines."),
    'wyvern': ("flying wyvern with dark olive-brown scales and red-brown bat wings", "FIRE BREATH", [
        "frame 1: it pulls its head back on the long neck, wings spread wide, chest swelling;",
        "frame 2: the head snaps forward toward the facing direction, jaws opening, a small orange glow in its mouth;",
        "frame 3: it breathes a SHORT burst of orange-yellow fire from its open mouth toward the facing direction (the flame touches the mouth and is only about as long as its head);",
        "frame 4: the fire fades to a few embers at the mouth, wings beating down."],
        "Image 2 is the concept art of the wyvern, including its fire-breath frame.", ['wyvern-anim.png'],
        "It stays airborne in every frame, legs tucked. No smoke clouds, no long fire stream."),
    'giant_leech': ("giant dark red-brown segmented leech with a round toothed mouth", "BITE", [
        "frame 1: the front end rears up high, the round toothed mouth opening;",
        "frame 2: it lunges forward toward the facing direction, mouth wide open showing the ring of teeth;",
        "frame 3: it strikes down at full reach, the mouth clamped on the ground in front of it;",
        "frame 4: it pulls back, bunching its body, mouth closing."],
        "Image 2 is the concept art of the giant leech.", ['giant_leech-anim.png'], "No blood, no water splashes."),
    'toad': ("giant warty olive-brown swamp toad with orange eyes", "TONGUE LASH", [
        "frame 1: it crouches low, its throat puffing out;",
        "frame 2: its wide mouth opens and a long pink tongue shoots out toward the facing direction;",
        "frame 3: the sticky tongue at full length in the facing direction, about as long as its body;",
        "frame 4: the tongue snaps back into its mouth, the toad still crouched."],
        "Image 2 is the concept art of the toad, including its tongue attack frame.", ['toad-anim.png'], "No slime splashes."),
}
DEATH = {
    'bandit_archer': "frame 1: hit, he staggers back, the bow slipping; frame 2: he falls to his knees; frame 3: he falls onto his side; frame 4: lying dead on the ground, the longbow beside him.",
    'bog_hag': "frame 1: hit, she shrieks and reels back; frame 2: she crumples to her knees clutching the staff; frame 3: she collapses forward; frame 4: lying dead, a heap of mossy rags with the skull staff beside her.",
    'forest_spirit': "frame 1: hit, it reels back, bark cracking; frame 2: it sinks to its knees, leaves falling; frame 3: it collapses, the body breaking apart; frame 4: only a low pile of broken branches, roots, moss and leaves with the antlers on top remains.",
    'drowner': "frame 1: hit, head thrown back, arms flailing; frame 2: it collapses to its knees; frame 3: it falls forward; frame 4: lying dead face down, a heap of grey limbs, hair and weeds.",
    'wyvern': "frame 1: hit in the air, it screeches, wings jerking up; frame 2: its wings fold and it drops; frame 3: it crashes onto the ground on its side; frame 4: lying dead on the ground, one wing spread flat, neck and tail limp.",
    'giant_leech': "frame 1: hit, it writhes and rears up; frame 2: it curls and twists; frame 3: it falls limp onto the ground; frame 4: lying dead, deflated and flat, curled in a loose heap.",
    'toad': "frame 1: hit, it jumps up in pain; frame 2: it lands on its side; frame 3: it rolls onto its back, legs twitching; frame 4: lying dead on its back, belly up, legs limp.",
}
for u, (desc, what, frames, rtxt, refs, extra) in ATK.items():
    nm = u.replace('_', ' ')
    tmpl = {'wyvern': 'flying', 'giant_leech': 'crawling', 'toad': 'hopping'}.get(u, 'walking')
    for d in FIVE:
        job(f'{u}-attack-{d}', act_row(nm, d, desc, frames, rtxt, tmpl, what, extra), ROW, [R + f't1-{u}-{d}.png'] + [R + r for r in refs])
    job(f'{u}-death', death2(nm, desc, DEATH[u], rtxt.split(',')[0] + '.'), DTH, [R + f't2-{u}.png'] + [R + r for r in refs])
