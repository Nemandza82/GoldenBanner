"""Wolf Queen (boss, finale of Green Valley; concept/Fearbane Bosses Wolf Queen.png) sprite prompts.
Image 1 = the Wolf King's finished sprite row for the same animation/direction (pose, facing, camera,
spacing; built from assets/units/wolf_king by hand), image 2 = concept turnaround, image 3 = concept face.
Usage: python art/wolf_queen/make_prompts.py; python art/wolf_queen/gen.py <sfx> key..."""
import json

D = 'art/wolf_queen'
FACING = {
    'S': 'facing SOUTH, toward the viewer (front view: we see her face, crown and chest; the body is foreshortened behind the head)',
    'SE': 'facing diagonally toward the LOWER RIGHT (south-east), top-down three-quarter view: face and crown turned to the lower right, chest and front legs nearest the viewer, rump and tail further away at the upper left; NOT a side profile',
    'E': 'facing EAST (side profile, head to the RIGHT)',
    'NE': 'facing diagonally toward the UPPER RIGHT (north-east), seen from behind three-quarter: we see her back, the red cloak, rump and tail nearest the viewer at the lower left, the head and crown turned away to the upper right; NOT a side profile',
    'N': 'facing NORTH, away from the viewer (back view: we see her rump, tail, the red cloak over her back and the back of the crown)',
}
QUEEN = ("The WOLF QUEEN (copy her design from images 2 and 3): a huge, regal and savage she-wolf, as big and heavy as the wolf in image 1, "
         "shaggy GREY-WHITE fur (light silver-grey with white tips and darker grey shading, NOT dark), amber eyes, a snarling mouth with big fangs, "
         "a GOLDEN CROWN with tall spikes and a RED gem on her head between the ears, a torn DARK RED CLOAK draped over her shoulders and back "
         "with ragged edges hanging down her flanks, and GOLD MEDALLIONS on chains at her chest and shoulders. "
         "The crown and the red cloak must be big and clearly readable even at small size.")
STYLE = ("Same size as the wolf in image 1. Pixel-art style with dark outline, muted dark-medieval colors, the same pixel size as image 1. "
         "Light from the front-right (lower right): lit fur on the sides facing the lower right, shade on the left. "
         "Same wolf, same size, design and colors in every frame. Every sprite fully opaque and drawn once (no ghost copies, no motion trails). "
         "Background: perfectly flat solid pure green (#00FF00), no gradient, no ground shadows, no grass, no blood. No text or labels. Only the sprites on green.")
ANIM = {
    'walk': ("a heavy, prowling WALK cycle: frame 1 front-left and back-right legs forward, frame 2 passing, frame 3 front-right and back-left legs forward, "
             "frame 4 passing; the legs clearly alternate, no two frames identical. Head held low, menacing, the cloak swaying."),
    'attack': ("a MAULING BITE attack: frame 1 crouches low, head down, fangs bared; frame 2 lunges forward toward the facing direction, jaws wide open, "
               "one front paw raised with claws out; frame 3 crashes down biting at full stretch toward the facing direction; frame 4 pulls back into the crouch, snarling. "
               "She never turns away from the facing direction."),
}
SINGLE = {
    'death': ("Create a sprite sheet with TWO rows of 4 frames (like image 1 shows one row: copy its poses). Row 1 faces SOUTH toward the viewer, row 2 faces EAST (side view, head right). "
              "A DEATH animation: frame 1 hit, rearing back with a howl of pain, head thrown up; frame 2 legs buckling, collapsing; frame 3 falling heavily onto her side, "
              "the golden crown slipping off; frame 4 lying dead on her side, legs stretched out, eyes closed, the crown fallen right next to her head, the red cloak spread under her."),
    'howl': ("Create a sprite sheet with TWO rows of 4 frames (like image 1 shows one row: copy its poses). Row 1 faces SOUTH toward the viewer in every frame, "
             "row 2 faces EAST (side view, head right) in every frame. A HOWL (summoning the pack): frame 1 stops, plants her legs, lowers her head; frame 2 raises her head; "
             "frame 3 full howl, head thrown back pointing at the sky, muzzle up, mouth open, chest out; frame 4 still howling, head slightly lower. Feet stay planted. No sound waves or effects."),
}
jobs = {}
for anim, body in ANIM.items():
    for d, face in FACING.items():
        k = f'{anim}-{d}'
        txt = (f"Image 1 is one row of 4 frames of a big wolf boss ({anim.upper()}), {face}. Copy its facing direction, camera angle, poses, size and spacing exactly; ignore its colors and design.\n"
               f"Images 2 and 3 are the concept art of the WOLF QUEEN boss (turnaround and face).\n\n"
               f"Draw ONE row of 4 frames: the Wolf Queen, {face} in EVERY frame, exactly the facing and camera angle of image 1: {body}\n"
               f"{QUEEN}\n{STYLE}\n")
        open(f'{D}/prompts/{k}.txt', 'w').write(txt)
        jobs[k] = [f'{D}/refs/pose-{anim}-{d}.png', f'{D}/refs/turnaround.png', f'{D}/refs/face.png']
for k, body in SINGLE.items():
    txt = (f"Image 1 is one row of 4 frames of a big wolf boss ({k.upper()}, facing south): copy its poses, camera and size; ignore its colors and design. "
           f"Images 2 and 3 are the concept art of the WOLF QUEEN boss (turnaround and face).\n\n{body}\n{QUEEN}\n{STYLE}\n")
    open(f'{D}/prompts/{k}.txt', 'w').write(txt)
    jobs[k] = [f'{D}/refs/pose-{k}-S.png', f'{D}/refs/turnaround.png', f'{D}/refs/face.png']
# portrait in the style of the other UI portraits (image 1 = an existing portrait)
open(f'{D}/prompts/portrait.txt', 'w').write(
    "Image 1 is an existing UI portrait of our game (style, framing, background, size of the head in the frame, pixel-art rendering). "
    "Images 2 and 3 are the concept art of the WOLF QUEEN boss.\n\nDraw the WOLF QUEEN's portrait in EXACTLY the style and framing of image 1: "
    "head and shoulders of the grey-white she-wolf, snarling, amber eyes, the spiked golden crown with the red gem, the torn dark red cloak and gold medallions at the shoulders. "
    "Same pixel-art rendering, outline, palette and background treatment as image 1. Square image, no text.\n")
jobs['portrait'] = ['assets/ui/portrait_wolf_king.png', f'{D}/refs/face.png', f'{D}/refs/hero.png']
json.dump(jobs, open(f'{D}/prompts/jobs.json', 'w'), indent=1)
