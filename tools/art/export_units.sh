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
# attack_S from its own one-row sheet (the S row of attack2 turns sideways); SW mirrors SE (attack2's SW row lunges right).
$S art/v4/rogue-attack2.png  --out assets/units/rogue --scale 4.6 --cell 72,64 --pick "attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16-19;attack_NW:20-23;attack_W:24-27"
$S art/v4/rogue-attack-s.png --grid 4,1 --out assets/units/rogue --scale 17.9 --cell 72,64 --pick "attack_S:0-3"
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
$S art/v3/wolf-attack.png    --out assets/units/wolf --scale 4.2  --cell 100,64 --pick "attack_E:24,25,29,28;attack_N:16,17,19,17"
# S/NE and SE attacks (2026-11-29): one 3-row sheet (S, SE, NE; its SE row faced sideways) + one SE row.
# Row 3 frame 11 turns to NW, so NE ends on its first crouch again. NW/SW/W mirror in game.
$S art/v4/wolf-attack-s-ne.png --out assets/units/wolf --scale 9.0  --cell 100,64 --pick "attack_S:0-3;attack_NE:8,9,10,8"
$S art/v4/wolf-attack-se.png   --out assets/units/wolf --scale 20.0 --cell 100,64 --despeckle 30 --pick "attack_SE:0-3"
$S art/v3/wolf-death.png     --out assets/units/wolf --scale 9.8 --cell 100,64 --pick "death_S:0-3;death_E:4-7"

# Projectiles (hand-placed pixels, colors from art/v4/arrow.png)
mkdir -p assets/units/projectiles
python art/v4/make_arrow.py assets/units/projectiles/arrow.png

# Creeps (v4). Cave sheets are brighter than our art: tone-match the green-screen sheet first.
mkdir -p art/v4/tm
TM="python tools/art/tone_match.py --green --strength 0.7"
for f in bandit-walk bandit-attack bandit-death cave_troll-walk cave_troll-walk-b cave_troll-walk-s cave_troll-attack cave_troll-death; do
  [ -f art/v4/$f.png ] && $TM art/v4/$f.png art/v4/tm/$f.png
done
# Wraith rows redone 2026-11-29 came out lighter: match them to the original wraith sheet (keyed copy in refs/).
for f in wraith-walk-nenw wraith-attack-ne; do
  python tools/art/tone_match.py --green --strength 1.0 --ref art/v4/refs/wraith-tone.png art/v4/$f.png art/v4/tm/$f.png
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
# Walk redone 2026-11-29 (clear lumbering gait). Sheet a = rows S, SE, E (its S row turns to SE, unused);
# sheet b = rows NE, N, NE (third row redrawn NE, flipped for NW); sheet s = one S row, frames 1 and 3 clip
# at the top, so the cycle is 0, 1 and their mirror images (the troll is symmetric, legs then alternate).
$S art/v4/tm/cave_troll-walk.png   --out assets/units/cave_troll --scale 6.0  --cell 96,104 --min-h 150 --pick "walk_SE:4-7;walk_E:8-11"
$S art/v4/tm/cave_troll-walk-b.png --out assets/units/cave_troll --scale 6.8  --cell 96,104 --min-h 150 --pick "walk_NE:0-3;walk_N:4-7;walk_NW:8f,9f,10f,11f"
$S art/v4/tm/cave_troll-walk-s.png --out assets/units/cave_troll --scale 15.6 --cell 96,104 --min-h 150 --pick "walk_S:0,1,0f,1f"
$S art/v4/tm/cave_troll-attack.png --out assets/units/cave_troll --scale 3.84 --cell 96,104 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12,13,14,14;attack_N:16,17,18,18"
$S art/v4/tm/cave_troll-death.png --grid 4,2 --out assets/units/cave_troll --scale 8.6 --cell 96,104 --pick "death_S:0-3;death_E:4-7"
# skeleton: basic melee (graveyard), ~53 px
$S art/v4/skeleton-walk.png   --out assets/units/skeleton --scale 5.0  --cell 64,72 --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16,17,19,17;walk_NW:20-23;walk_W:24-27;walk_SW:28-31"
$S art/v4/skeleton-attack.png --out assets/units/skeleton --scale 5.56 --cell 80,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12,13,15,14;attack_N:18-21"
$S art/v4/skeleton-death.png --grid 4,2 --out assets/units/skeleton --scale 11.6 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# wraith: tougher ranged caster (graveyard), ~60 px, floats
# NE/NW walk rows of wraith-walk.png showed the face (side view): replaced by their own 2-row sheet (2026-11-29).
$S art/v4/wraith-walk.png   --out assets/units/wraith --scale 4.4  --cell 72,72 --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_N:16-19;walk_W:24-27;walk_SW:28-31"
$S art/v4/tm/wraith-walk-nenw.png --grid 4,2 --out assets/units/wraith --scale 11.4 --cell 72,72 --despeckle 6 --pick "walk_NE:0-3;walk_NW:4-7"
# attack_NE from its own row (the old one faced SE); frame 0 of that row faces the viewer, so it starts on frame 1.
$S art/v4/wraith-attack.png --out assets/units/wraith --scale 5.11 --cell 72,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_N:16-19"
$S art/v4/tm/wraith-attack-ne.png --grid 4,1 --out assets/units/wraith --scale 20.0 --cell 72,72 --despeckle 6 --pick "attack_NE:1,1,2,3"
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
