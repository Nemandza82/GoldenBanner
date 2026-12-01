#!/bin/sh
# Wolf Queen (boss, Green Valley finale; concept/Fearbane Bosses Wolf Queen.png), approved 2026-11-30.
# Back views / attack_N / death / attack_SE / howl came out beige or darker: their fur is matched to the front/side
# sheets by script first (art/wolf_queen/fur_match.py -> art/wolf_queen/tm/; cloak and gold untouched).
python art/wolf_queen/fur_match.py walk-N-c walk-NE-c attack-N-b attack-NE-b death-b attack-SE-b:0.5 howl-a:0.3 >/dev/null
# One-row (or 2x2) sheets per direction, poses from the Wolf King's rows (art/wolf_queen/make_prompts.py, gen.py);
# scales from art/v5/fit_scale.py against wolf_king (same boss size class, ~1.45x dire wolf). W/SW/NW are flips.
OUT=${OUT:-assets/units/wolf_queen}
S="python tools/art/slice_sheet.py"; Q=art/wolf_queen/src; T=art/wolf_queen/tm; C="--cell 168,124 --min-h 150 --isolate --despeckle 8"
$S $Q/walk-S-a.png   $C --out $OUT --scale 11.40 --pick "walk_S:0-3"
$S $Q/walk-SE-a.png  $C --out $OUT --scale 10.61 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S $Q/walk-E-a.png   $C --out $OUT --scale 7.25  --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S $T/walk-NE-c.png  $C --out $OUT --scale 11.35 --pick "walk_NE:0-3;walk_NW:0f,1f,2f,3f"
$S $T/walk-N-c.png   $C --out $OUT --scale 11.35 --pick "walk_N:0-3"
$S $Q/attack-S-a.png  $C --out $OUT --scale 11.19 --pick "attack_S:0-3"
$S $T/attack-SE-b.png $C --out $OUT --scale 8.65  --pick "attack_SE:0-3"
$S $Q/attack-E-a.png  $C --out $OUT --scale 9.88  --pick "attack_E:0-3"
$S $T/attack-NE-b.png $C --out $OUT --scale 9.76  --pick "attack_NE:0-3"
$S $T/attack-N-b.png  $C --out $OUT --scale 14.06 --pick "attack_N:0-3"
$S $T/death-b.png --cell 168,124 --min-h 150 --out $OUT --scale 6.86 --pick "death_S:4,6,2,3;death_E:4,6,2,3"
$S $T/howl-a.png  --cell 168,124 --min-h 150 --isolate --out $OUT --scale 10.2 --pick "howl_S:0-3;howl_E:4-7"
# UI portrait: crop of the concept hero image (like portrait_wolf_king), 96x104, box filter
python -c "from PIL import Image; c=Image.open('concept/Fearbane Bosses Wolf Queen.png').convert('RGB'); f=1536/1400; c.crop(tuple(int(v*f) for v in (255,40,655,474))).resize((96,104),Image.BOX).save('assets/ui/portrait_wolf_queen.png')"
