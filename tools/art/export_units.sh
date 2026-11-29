#!/usr/bin/env bash
# Re-exports all unit frames from the AI sheets (art/v3) into assets/units/<unit>/.
# Frame picks reference blob indices printed by: slice_sheet.py <sheet> --index <contact.png>
# Missing directions are resolved in-game (mirror W<->E etc., or nearest available direction).
# Scales are chosen so every unit has the same on-screen size as its walk cycle.
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
rm -rf assets/units && mkdir -p assets/units
ALL8="S:0-3;SE:4-7;E:8-11;NE:12-15;N:16-19;NW:20-23;W:24-27;SW:28-31"
pick() { echo "$ALL8" | sed "s/\([A-Z]*\):/$1_\1:/g"; }

# Warrior
$S art/v3/warrior-walk.png   --out assets/units/warrior --scale 5.0  --cell 64,64 --pick "$(pick walk)"
$S art/v3/warrior-attack.png --out assets/units/warrior --scale 4.4  --cell 72,64 --pick "$(pick attack)"
$S art/v3/warrior-death.png  --out assets/units/warrior --scale 10.4 --cell 80,64 --pick "death_S:0-3;death_SE:4-7"

# Rogue (v4 redesign 2026-11-28: charcoal hood, gold trim, red scarf). Old v3 frames: art/v3/rogue-old-frames/
$S art/v4/rogue-walk.png     --out assets/units/rogue --scale 4.6 --cell 64,64 --pick "$(pick walk)"
$S art/v4/rogue-attack2.png  --out assets/units/rogue --scale 4.6 --cell 72,64 --pick "$(pick attack)"
$S art/v4/rogue-death-clean.png --grid 4,2 --out assets/units/rogue --scale 10.8 --cell 80,64 --pick "death_S:0-3;death_SE:4-7"

# Ranger (v4)
# Cells are 72 high because the drawn bow reaches above the head. attack_S comes from a second sheet
# (the model cannot foreshorten a shot at the viewer: she faces us and shoots sideways).
$S art/v4/ranger-walk.png    --out assets/units/ranger --scale 4.9 --cell 64,72 --pick "$(pick walk)"
$S art/v4/ranger-attack.png  --out assets/units/ranger --scale 4.9 --cell 72,72 --pick "attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16-19;attack_NW:20-23"
$S art/v4/ranger-attack-s.png --out assets/units/ranger --scale 10.6 --cell 72,72 --pick "attack_S:0-3"
$S art/v4/ranger-death.png --grid 4,2 --out assets/units/ranger --scale 10.6 --cell 80,72 --pick "death_S:0-3;death_SE:4-7"

# Wolf
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 4.0  --cell 100,64 --pick "$(pick walk)"
$S art/v3/wolf-attack.png    --out assets/units/wolf --scale 4.2  --cell 100,64 --pick "attack_E:24,25,29,28;attack_N:16,17,19,17;attack_S:0"
$S art/v3/wolf-death.png     --out assets/units/wolf --scale 9.8 --cell 100,64 --pick "death_S:0-3;death_E:4-7"

# Projectiles (hand-placed pixels, colors from art/v4/arrow.png)
mkdir -p assets/units/projectiles
python art/v4/make_arrow.py assets/units/projectiles/arrow.png

# Creeps (v4). Cave sheets are brighter than our art: tone-match the green-screen sheet first.
TM="python tools/art/tone_match.py --green --strength 0.7"
for f in bandit-walk bandit-attack bandit-death cave_troll-walk cave_troll-attack cave_troll-death; do
  [ -f art/v4/$f.png ] && $TM art/v4/$f.png art/v4/tm/$f.png
done
# One cell height per unit for all anims (UnitView centres frames; feet stay on the same line).
# Attack/death sheets have 5 rows (S, SE, E, NE, N) or 2 rows (S, E); the game mirrors the rest.
A5="S:0-3;SE:4-7;E:8-11;NE:12-15;N:16-19"
pick5() { echo "$A5" | sed "s/\([A-Z]*\):/$1_\1:/g"; }
# bandit: basic melee swarmer (mountain cave), ~52 px
$S art/v4/tm/bandit-walk.png     --out assets/units/bandit --scale 5.2  --cell 64,64 --pick "$(pick walk)"
$S art/v4/tm/bandit-attack.png   --out assets/units/bandit --scale 5.56 --cell 72,64 --pick "$(pick5 attack)"
$S art/v4/tm/bandit-death.png --grid 4,2 --out assets/units/bandit --scale 10.5 --cell 72,64 --pick "death_S:0-3;death_E:4-7"
# cave_troll: slow brute (mountain cave), ~72 px tall, ~70 wide
$S art/v4/tm/cave_troll-walk.png   --out assets/units/cave_troll --scale 3.7  --cell 96,104 --pick "walk_S:20-23;walk_SE:28-31;walk_E:8-11;walk_NW:12-15;walk_N:0-3"
$S art/v4/tm/cave_troll-attack.png --out assets/units/cave_troll --scale 3.84 --cell 96,104 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16,17,18,18"
$S art/v4/tm/cave_troll-death.png --grid 4,2 --out assets/units/cave_troll --scale 8.6 --cell 96,104 --pick "death_S:0-3;death_E:4-7"
# skeleton: basic melee (graveyard), ~53 px
$S art/v4/skeleton-walk.png   --out assets/units/skeleton --scale 5.0  --cell 64,72 --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16,17,19,17;walk_NW:20-23;walk_W:24-27;walk_SW:28-31"
$S art/v4/skeleton-attack.png --out assets/units/skeleton --scale 5.56 --cell 80,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12,13,15,14;attack_N:18-21"
$S art/v4/skeleton-death.png --grid 4,2 --out assets/units/skeleton --scale 11.6 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# wraith: tougher ranged caster (graveyard), ~60 px, floats
$S art/v4/wraith-walk.png   --out assets/units/wraith --scale 4.4  --cell 72,72 --pick "$(pick walk)"
$S art/v4/wraith-attack.png --out assets/units/wraith --scale 5.11 --cell 72,72 --pick "$(pick5 attack)"
$S art/v4/wraith-death.png --grid 4,2 --out assets/units/wraith --scale 10.5 --cell 72,72 --pick "death_S:0-3;death_E:4-7"

# Worker (town NPC, v4, from concept/Fearbane Town NPC Concept Art.png): builds and repairs, ~50 px (smaller than heroes).
# "work" = looping hammering. The model would not keep per-row facing on a 5-row sheet, so every direction
# except E is its own one-row sheet (ref: that walk row + the E work row); E comes from worker-work-a.png row 3.
# Scales differ per sheet because the one-row sheets are drawn much larger; each matches the walk height.
$S art/v4/worker-walk.png      --out assets/units/worker --scale 5.0  --cell 64,64 --min-h 120 --pick "$(pick walk)"
$S art/v4/worker-work-S.png    --out assets/units/worker --scale 21.0 --cell 80,64 --min-h 120 --pick "work_S:0-3"
$S art/v4/worker-work-SE-b.png --out assets/units/worker --scale 18.7 --cell 80,64 --min-h 120 --pick "work_SE:0-3"
$S art/v4/worker-work-a.png    --out assets/units/worker --scale 5.5  --cell 80,64 --min-h 120 --pick "work_E:8-11"
$S art/v4/worker-work-NE.png   --out assets/units/worker --scale 19.4 --cell 80,64 --min-h 120 --pick "work_NE:0-3"
$S art/v4/worker-work-N-b.png  --out assets/units/worker --scale 20.4 --cell 80,64 --min-h 120 --pick "work_N:0-3"
$S art/v4/worker-death.png --grid 4,2 --out assets/units/worker --scale 10.6 --cell 80,64 --pick "death_S:0-3;death_E:4-7"
