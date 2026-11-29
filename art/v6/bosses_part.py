# ---------------- bosses (content 6): walks, one row per direction ----------------
BA = ("the BONE ABBOT, an undead skeletal abbot (a boss, tall and imposing): a grinning skull face deep in a tattered grey-brown hood, long ragged "
      "grey-brown robes with a torn hem, a DARK RED stole hanging down the front with a gold cross, a dark red mantle over the shoulders, a rosary of "
      "bone beads and small skulls, a belt with pouches, bony hands and bare bony feet, and a tall dark BRONZE STAFF topped with a spiked ring "
      "(a sun-wheel) with small bronze BELLS hanging from it, held upright in his right hand")
BA_REFS = ("Images 2, 3 and 4 show the BONE ABBOT from our concept art (his large sprite, a turnaround row: front, side, back, three-quarter, "
           "and detail close-ups of his skull face and bell staff): copy his design and colors exactly.")
BM = ("the BOG MOTHER, a huge grotesque swamp matriarch (a boss, much bigger and bulkier than a man): hunched, with bare twisted BRANCHES like antlers "
      "growing from her head, long stringy white-grey hair, a monstrous grey face with a wide fanged mouth, a heavy body draped in hanging green MOSS "
      "and rotting brown rags, orange-brown MUSHROOMS growing on her shoulders and back, a bloated pale belly with sores, a belt of hanging SKULLS "
      "and bone charms, and long arms with big clawed hands")
BM_REFS = ("Images 2, 3 and 4 show the BOG MOTHER from our concept art (her large sprite, a turnaround row: front, side, back, three-quarter, and "
           "detail close-ups of her face, mushrooms and skulls): copy her design and colors exactly.")
DG = ("the THREE-HEADED DRAGON, an ancient huge boss dragon: a massive four-legged body with dark bronze-brown scales and a pale tan ribbed belly, "
      "big folded bat-like WINGS with dark red-brown membranes, a long spiked tail, and THREE long necks with three horned, fanged dragon HEADS "
      "(the middle one a bit higher), glowing orange throats")
DG_REFS = ("Images 2 and 3 show the THREE-HEADED DRAGON from our concept art (its portrait with the three heads, and its sprite row): copy its design and colors exactly.")
BOSS = {
    'bone_abbot': (BA, 'war', "Slow solemn walk: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; the tattered robe hem swings, the staff moves with him.",
                   BA_REFS, ['bone_abbot-face.png', 'bone_abbot-turn.png', 'bone_abbot-detail.png'], 'walking',
                   {"N": "We see only his back: hood, red mantle and ragged robe, the bell staff beside him."}),
    'bog_mother': (BM, 'troll', "Heavy lumbering shuffle: frame 1 left foot forward, frame 2 passing, frame 3 right foot forward, frame 4 passing; her bulk sways, the moss swings.",
                   BM_REFS, ['bog_mother-face.png', 'bog_mother-turn.png', 'bog_mother-detail.png'], 'walking',
                   {"N": "We see only her back: the mossy hump covered in mushrooms, the branch antlers and hair."}),
    'three_headed_dragon': (DG, 'wk', "Heavy prowling walk on four legs: frame 1 front-left and back-right legs forward, frame 2 passing, frame 3 front-right and back-left legs forward, frame 4 passing; the three heads sway, wings folded on its back.",
                            DG_REFS, ['dragon-face.png', 'dragon-anim.png'], 'walking',
                            {"S": "We see the three heads and the chest coming toward us, the body foreshortened behind them, wings folded.",
                             "N": "We see its back, folded wings and tail, the three necks rising ahead, heads seen from behind."}),
}
for u, (desc, tm, gait, rtxt, refs, verb, views) in BOSS.items():
    nm = u.replace('_', ' ')
    for d in SIX:
        job(f'{u}-walk-{d}', walk_row(nm, d, desc, gait, tmpl='grey creature', refs_txt=rtxt, view=views.get(d, VIEWS.get(d, '')), verb=verb),
            ROW, [R + f't1-{tm}-{d}.png'] + [R + r for r in refs])

# retries: bone abbot E (the first E row was a three-quarter view, used as SE), NE (off-model) and NW (faced SW);
# bog mother N and NW (frames turned sideways); dragon E (scattered frames of different sizes)
def retry(u, d, tm, design_ref, extra_view):
    desc, _, gait, rtxt, refs, verb, views = BOSS[u]
    nm = u.replace('_', ' ')
    t = walk_row(nm, d, desc, gait, tmpl='grey creature',
                 refs_txt=f"Image 2 is our {nm.upper()} walking toward the viewer: copy its exact design, colors, proportions and pixel style. " + rtxt.replace('Images 2, 3 and 4', 'Images 3, 4 and 5').replace('Images 2 and 3', 'Images 3 and 4'),
                 view=extra_view, verb=verb,
                 extra="Exactly 4 frames in ONE horizontal row, evenly spaced, all the same size; every frame has exactly the same facing.")
    job(f'{u}-walk-{d}2', t, ROW, [R + f't1-{tm}-{d}.png', design_ref] + [R + r for r in refs])
retry('bone_abbot', 'E', 'war', 'art/v6/bone_abbot-walk-S.png', "TRUE SIDE PROFILE facing right: we see his right side, the skull in profile inside the hood, the staff in front of him; we do NOT see his chest or the front of the red stole.")
retry('bone_abbot', 'NE', 'war', 'art/v6/bone_abbot-walk-S.png', "Back three-quarter view: we see his back with the hood up and the dark red mantle, and a little of his right side; the face is hidden inside the hood. Same tattered grey-brown robes and the same bronze bell staff as image 2.")
retry('bone_abbot', 'NW', 'war', 'art/v6/bone_abbot-walk-S.png', "Back three-quarter view toward the upper LEFT: we see his back with the hood up and the dark red mantle, and a little of his left side; the face and the front of the red stole are hidden. The staff is in his right hand, on the far side.")
retry('bog_mother', 'N', 'troll', 'art/v6/bog_mother-walk-S.png', "STRAIGHT BACK VIEW in every frame: we see only her broad mossy back covered in mushrooms, the branch antlers and white hair from behind; she is not turned left or right, no face, no profile.")
retry('bog_mother', 'NW', 'troll', 'art/v6/bog_mother-walk-S.png', "Back three-quarter view toward the upper LEFT in every frame: we see her mossy mushroom-covered back and a little of her left side and left arm; the face is hidden.")
retry('three_headed_dragon', 'E', 'wk', 'art/v6/three_headed_dragon-walk-S.png', "TRUE SIDE PROFILE facing right in every frame: body horizontal, the three necks and heads to the right (one behind the other), tail stretched to the left, wings folded on its back.")
# second retry for the bone abbot: a robed staff-bearer (priestess walk rows, grey) as the facing template
for _d, _v in [('E', "TRUE SIDE PROFILE facing right exactly like image 1: we see his right side, the skull in profile inside the hood, the bell staff in front of him."),
               ('NE', "Back three-quarter view exactly like image 1: we see his BACK (dark red mantle over the shoulders, hood from behind) and a little of his right side; no face, no front of the robe."),
               ('NW', "Back three-quarter view toward the upper LEFT exactly like image 1: we see his BACK (dark red mantle, hood from behind) and a little of his left side; no face, no front of the robe, the staff beside him.")]:
    retry('bone_abbot', _d, 'pr', 'art/v6/bone_abbot-walk-S.png', _v)
    JOBS[f'bone_abbot-walk-{_d}3'] = JOBS.pop(f'bone_abbot-walk-{_d}2'); TEXT[f'bone_abbot-walk-{_d}3'] = TEXT.pop(f'bone_abbot-walk-{_d}2').replace('grey creature', 'grey robed figure with a staff')
