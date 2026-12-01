#!/usr/bin/env bash
# Re-exports all unit frames from the AI sheets (art/v3) into assets/units/<unit>/.
# Frame picks reference blob indices printed by: slice_sheet.py <sheet> --index <contact.png>
# Missing directions are resolved in-game (mirror W<->E etc., or nearest available direction).
# Scales are chosen so every unit has the same on-screen size as its walk cycle.
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
rm -rf assets/units && mkdir -p assets/units art/v7/tm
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
# Cells are 72 high because the drawn bow reaches above the head.
# v7 (2026-11-29): S, SE, N and NW shots are one-row sheets (art/v7). S is a real shot at the viewer (bow vertical in front
# of the chest, arrow head-on); the old S/N/NW rows shot sideways. N is mixed from two tries (art/v7/mix.py): the
# model keeps turning the full draw to the left or right, only the centered frames are used.
$S art/v4/ranger-walk.png    --out assets/units/ranger --scale 4.9 --cell 64,72 --pick "$(pick walk)"
$S art/v4/ranger-attack.png  --out assets/units/ranger --scale 4.9 --cell 72,72 --pick "attack_E:8-11;attack_NE:12-15"
$S art/v7/ranger-attack-S.png  --grid 4,1 --isolate --out assets/units/ranger --scale 20.0 --cell 72,72 --pick "attack_S:0-3"
$S art/v7/ranger-attack-SE.png --grid 4,1 --isolate --out assets/units/ranger --scale 19.0 --cell 72,72 --pick "attack_SE:0-3"
python art/v7/mix.py art/v7/tm/ranger-attack-N-mix.png art/v7/ranger-attack-N2.png:0 art/v7/ranger-attack-N.png:1:0.825 art/v7/ranger-attack-N2.png:1 art/v7/ranger-attack-N.png:1:0.825 >/dev/null
$S art/v7/tm/ranger-attack-N-mix.png --grid 4,1 --isolate --out assets/units/ranger --scale 17.0 --cell 72,72 --pick "attack_N:0-3"
$S art/v7/ranger-attack-NW.png --grid 4,1 --isolate --out assets/units/ranger --scale 18.0 --cell 72,72 --pick "attack_NW:0-3"
$S art/v4/ranger-death.png --grid 4,2 --out assets/units/ranger --scale 10.6 --cell 80,72 --pick "death_S:0-3;death_SE:4-7"

# Wolf
# Front/back walk rows are drawn much taller than the side view (58-62 px at the side-view scale): they get their own
# scale so they are ~44-46 px tall, like the dire wolf's per-row scaling (2026-11-29).
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 4.0  --cell 100,64 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_NW:20-23;walk_W:24-27;walk_SW:28-31"
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 5.25 --cell 100,64 --pick "walk_S:0-3"
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 5.4  --cell 100,64 --pick "walk_N:16-19"
# attack_N (v7): the old N row was a static back view; the new one-row bite stays a back view (rears up in frame 3).
$S art/v3/wolf-attack.png    --out assets/units/wolf --scale 4.2  --cell 100,64 --pick "attack_E:24,25,29,28"
$S art/v7/wolf-attack-N.png  --grid 4,1 --isolate --out assets/units/wolf --scale 19.2 --cell 100,64 --pick "attack_N:0-3"
# S/NE and SE attacks (2026-11-29): one 3-row sheet (S, SE, NE; its SE row faced sideways) + one SE row.
# Row 3 frame 11 turns to NW, so NE ends on its first crouch again. NW/SW/W mirror in game.
$S art/v4/wolf-attack-s-ne.png --out assets/units/wolf --scale 9.0  --cell 100,64 --pick "attack_NE:8,9,10,8"
# attack_S scaled down with the walk S row (v7 rescale, 2026-11-29).
$S art/v4/wolf-attack-s-ne.png --out assets/units/wolf --scale 10.6 --cell 100,64 --pick "attack_S:0-3"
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

# ---- Content 5 (2026-11-29, art/v5): priestess, mage, dire_wolf, wild_boar, ghoul, wolf_king, bandit_lord ----
# Sources, prompts and refs are in art/v5/. art/v5/fit_scale.py picks each sheet's scale so its body height
# matches the walk of the same direction (one-row sheets are drawn much larger than 8-row ones).
# Priestess (healer, Hero Units Concept Sheet). Cells 72 high: the sun-cross staff reaches above the hood.
# attack = two-handed staff strike; the 5-row attack sheet turned every row to SE, so S/E/NE/N are one-row sheets.
# cast = healing prayer with the staff lighting up (5-row sheet; its E row lost the staff, redone as one row).
$S art/v5/priestess-walk.png --out assets/units/priestess --scale 4.9 --cell 64,72 --pick "walk_S:1-4;walk_SE:5-8;walk_E:9-12;walk_NE:13-16;walk_N:17-20;walk_NW:21-24;walk_W:9f,10f,11f,12f;walk_SW:5f,6f,7f,8f"
$S art/v5/priestess-attack.png --isolate --out assets/units/priestess --scale 6.85 --cell 88,72 --pick "attack_SE:4-7"
$S art/v5/priestess-attack-S.png --grid 4,1 --isolate  --out assets/units/priestess --scale 20.3 --cell 88,72 --pick "attack_S:0-3"
$S art/v5/priestess-attack-E2.png --grid 4,1 --isolate --out assets/units/priestess --scale 17.3 --cell 88,72 --pick "attack_E:0-3"
$S art/v5/priestess-attack-NE.png --grid 4,1 --isolate --out assets/units/priestess --scale 17.1 --cell 88,72 --pick "attack_NE:0-3"
$S art/v5/priestess-attack-N.png --grid 4,1 --isolate  --out assets/units/priestess --scale 16.2 --cell 88,72 --pick "attack_N:0-3"
$S art/v5/priestess-cast.png --grid 5,5 --isolate --out assets/units/priestess --scale 5.8 --cell 64,72 --despeckle 4 --pick "cast_S:1,2,3,4;cast_SE:5,7,8,9;cast_NE:15-18;cast_N:19-22"
$S art/v5/priestess-cast-E.png --grid 4,1 --isolate --out assets/units/priestess --scale 19.3 --cell 64,72 --despeckle 4 --pick "cast_E:0-3"
$S art/v5/priestess-death.png --grid 4,2 --out assets/units/priestess --scale 12.2 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Mage (Hero Units II, purple robe): attack = fire bolt from the free hand. NE frame 12 has a doubled staff: starts on 13.
python art/v5/make_firebolt.py assets/units/projectiles/firebolt.png
$S art/v5/mage-walk.png   --out assets/units/mage --scale 4.9 --cell 64,72 --pick "$(pick walk)"
$S art/v5/mage-attack.png --isolate --out assets/units/mage --scale 5.77 --cell 80,72 --pick "attack_SE:4-7;attack_E:8-11;attack_NE:13,13,14,15;attack_N:16-19"
# attack_S (v7): the 5-row sheet cast to the right hand; the one-row sheet pushes the fireball straight at the viewer.
$S art/v7/mage-attack-S.png --grid 4,1 --isolate --out assets/units/mage --scale 21.0 --cell 80,72 --pick "attack_S:0-3"
$S art/v5/mage-death.png --grid 4,2 --out assets/units/mage --scale 11.7 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Dire wolf (Forest Creature Concept, alpha): ~1.3x the wolf (side view ~92x54). The 8-row sheet only got E right
# (its S/N rows were static and far too tall, its SE/NE rows were side views, W/SW broken), so S, SE, NE, N
# and NW are one-row sheets. Scales differ per row on purpose: front/back views are scaled to ~56-58 px tall
# (the model draws them much taller than the side view; the old wolf shows that problem).
# NE/NW rows came out much whiter: tone-matched to the main dire wolf sheet (keyed copy in refs/).
mkdir -p art/v5/tm
for f in dire_wolf-walk-NE dire_wolf-walk-NW; do
  python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/dire_wolf-tone.png art/v5/$f.png art/v5/tm/$f.png
done
$S art/v5/dire_wolf-walk.png    --isolate --out assets/units/dire_wolf --scale 5.33 --cell 120,72 --pick "walk_E:12-15;walk_W:12f,13f,14f,15f"
$S art/v5/dire_wolf-walk.png    --isolate --out assets/units/dire_wolf --scale 6.76 --cell 120,72 --pick "walk_N:16-19"
$S art/v5/dire_wolf-walk-S.png   --grid 4,1 --isolate --out assets/units/dire_wolf --scale 22.6 --cell 120,72 --pick "walk_S:0-3"
$S art/v5/dire_wolf-walk-SE2.png --isolate --out assets/units/dire_wolf --scale 19.1 --cell 120,72 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/dire_wolf-walk-NE.png  --grid 4,1 --isolate --out assets/units/dire_wolf --scale 20.9 --cell 120,72 --pick "walk_NE:0-3"
$S art/v5/tm/dire_wolf-walk-NW.png  --grid 4,1 --isolate --out assets/units/dire_wolf --scale 19.0 --cell 120,72 --pick "walk_NW:0-3"
# Dire wolf bite: one-row sheets (SE and E sheets came back with 2 rows; the first row is used). The SE sheet is
# darker: tone-matched. First NE/N tries turned sideways or got ghost copies; NE2/N2 use the side-view bite as a
# motion reference only. N2 frames 1-3 lean toward NE (the model cannot draw a lunge straight away from us).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/dire_wolf-tone.png art/v5/dire_wolf-attack-SE.png art/v5/tm/dire_wolf-attack-SE.png
$S art/v5/dire_wolf-attack-S.png     --grid 4,1 --isolate --out assets/units/dire_wolf --scale 17.3 --cell 120,72 --pick "attack_S:0-3"
$S art/v5/tm/dire_wolf-attack-SE.png --isolate --out assets/units/dire_wolf --scale 10.5 --cell 120,72 --pick "attack_SE:0-3"
$S art/v5/dire_wolf-attack-E.png     --isolate --out assets/units/dire_wolf --scale 8.0  --cell 120,72 --pick "attack_E:0-3"
$S art/v5/dire_wolf-attack-NE2.png   --grid 4,1 --isolate --out assets/units/dire_wolf --scale 16.0 --cell 120,72 --pick "attack_NE:0-3"
# attack_N (v7): N2 reared up into a side view. The new row stays a back view except frame 1 (turns left): skipped.
$S art/v7/dire_wolf-attack-N.png     --grid 4,1 --isolate --out assets/units/dire_wolf --scale 16.4 --cell 120,72 --pick "attack_N:0,2,2,3"
$S art/v5/dire_wolf-death.png --grid 4,2 --out assets/units/dire_wolf --scale 12.0 --cell 120,72 --pick "death_S:0-3;death_E:4-7"
# Wild boar (Forest Creature Concept): stocky charger, side view ~76x44 (wolf 71x40). Its W/SW walk rows came out
# two-headed (tusks at both ends): W/SW mirror E/SE. The S row is scaled a bit smaller (drawn too tall).
$S art/v5/wild_boar-walk.png --isolate --out assets/units/wild_boar --scale 5.0 --cell 100,64 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_NW:20-23;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
$S art/v5/wild_boar-walk.png --isolate --out assets/units/wild_boar --scale 5.5 --cell 100,64 --pick "walk_S:0-3;walk_N:16-19"
# Boar gore: one-row sheets. SE has two faded ghost copies above (blobs 0, 1: skipped); NE came back with two rows
# of near-side views, row 2 (blobs 3-6) reads best as NE.
$S art/v5/wild_boar-attack-S.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 19.7 --cell 100,64 --despeckle 6 --pick "attack_S:0-3"
# SE, NE, N (v7): the old rows were near-side views. The new SE sheet has a faded ghost row above (painted out by clean_top.py);
# NE2 is a back three-quarter view; N frame 1 turns to NE (skipped).
python art/v7/clean_top.py art/v7/wild_boar-attack-SE.png art/v7/tm/wild_boar-attack-SE.png 433
$S art/v7/tm/wild_boar-attack-SE.png --min-h 120 --isolate --out assets/units/wild_boar --scale 13.1 --cell 100,64 --despeckle 6 --pick "attack_SE:0-3"
$S art/v5/wild_boar-attack-E.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 9.6 --cell 100,64 --despeckle 6 --pick "attack_E:0-3"
$S art/v7/wild_boar-attack-NE2.png --grid 4,1 --isolate --out assets/units/wild_boar --scale 14.85 --cell 100,64 --despeckle 6 --pick "attack_NE:0-3"
$S art/v7/wild_boar-attack-N.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 19.0 --cell 100,64 --despeckle 6 --pick "attack_N:0,2,2,3"
$S art/v5/wild_boar-death.png --grid 4,2 --out assets/units/wild_boar --scale 11.5 --cell 100,64 --pick "death_S:0-3;death_E:4-7"
# Ghoul (Graveyard Creature Compendium): fast hunched flesh-eater, ~46-48 px. The 8-row sheet drew almost every
# row as an E profile (3 frames per row): only E is used (frames 4, 5, 6, 5). S, SE, NE, N are one-row sheets;
# the NW sheet faced NE again, so it is flipped (own frames, not a mirror of the NE row). NE red is brighter: tone-matched.
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/ghoul-tone.png art/v5/ghoul-walk-NE.png art/v5/tm/ghoul-walk-NE.png
$S art/v5/ghoul-walk.png      --isolate --out assets/units/ghoul --scale 5.7  --cell 64,72 --pick "walk_E:4,5,6,5;walk_W:4f,5f,6f,5f"
$S art/v5/ghoul-walk-S.png    --grid 4,1 --isolate --out assets/units/ghoul --scale 24.5 --cell 64,72 --pick "walk_S:0-3"
$S art/v5/ghoul-walk-SE.png   --grid 4,1 --isolate --out assets/units/ghoul --scale 22.6 --cell 64,72 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/ghoul-walk-NE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 24.6 --cell 64,72 --pick "walk_NE:0-3"
$S art/v5/ghoul-walk-N.png    --grid 4,1 --isolate --out assets/units/ghoul --scale 24.1 --cell 64,72 --pick "walk_N:0-3"
$S art/v5/ghoul-walk-NW.png   --grid 4,1 --isolate --out assets/units/ghoul --scale 23.9 --cell 64,72 --pick "walk_NW:0f,1f,2f,3f"
# Ghoul claw lunge: one-row sheets (scales from the crouched last frame, nudged up since it crouches lower than
# the walk). N frame 0 faced the viewer: the N cycle is 3, 1, 2, 3. The death sheet has text labels (dropped by --min-h).
$S art/v5/ghoul-attack-S.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 18.5 --cell 80,72 --despeckle 6 --pick "attack_S:0-3"
$S art/v5/ghoul-attack-SE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 18.0 --cell 80,72 --despeckle 6 --pick "attack_SE:0-3"
$S art/v5/ghoul-attack-E.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 17.0 --cell 80,72 --despeckle 6 --pick "attack_E:0-3"
$S art/v5/ghoul-attack-NE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 16.5 --cell 80,72 --despeckle 6 --pick "attack_NE:0-3"
$S art/v5/ghoul-attack-N.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 17.0 --cell 80,72 --despeckle 6 --pick "attack_N:3,1,2,3"
$S art/v5/ghoul-death.png --isolate --min-h 150 --out assets/units/ghoul --scale 12.0 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Wolf King (Boss Concept Art): ~2x the wolf (side view ~139x78 plus crown). One-row sheets per direction, poses
# copied from the dire wolf rows. E came as a 2x2 grid whose bottom row faced W (flipped). The first SE try was a
# brown side view (SE2 used); the NE row came out light grey (tone-matched); the NW row faced NE (flipped).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/wolf_king-tone.png art/v5/wolf_king-walk-NE.png art/v5/tm/wolf_king-walk-NE.png
$S art/v5/wolf_king-walk-E3.png  --grid 2,2 --isolate --out assets/units/wolf_king --scale 9.5  --cell 168,124 --pick "walk_E:0,1,2f,3f;walk_W:0f,1f,2,3"
$S art/v5/wolf_king-walk-S.png   --grid 4,1 --isolate --out assets/units/wolf_king --scale 15.4 --cell 168,124 --pick "walk_S:0-3"
$S art/v5/wolf_king-walk-SE2.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 12.2 --cell 168,124 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/wolf_king-walk-NE.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 14.0 --cell 168,124 --pick "walk_NE:0-3"
$S art/v5/wolf_king-walk-N.png   --grid 4,1 --isolate --out assets/units/wolf_king --scale 15.3 --cell 168,124 --pick "walk_N:0-3"
$S art/v5/wolf_king-walk-NW.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 13.0 --cell 168,124 --pick "walk_NW:0f,1f,2f,3f"
# Wolf King mauling bite (one-row sheets; NE and N rear up in near-side view in frames 1-2: best of the tries).
# howl = "howl_S"/"howl_E" (2-row sheet; its E row came out brown: the whole sheet is tone-matched to the walk).
# The death sheet drew both rows from the side; row 1 is used as death_S. The fallen crown stays (--grid).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/wolf_king-tone.png art/v5/wolf_king-howl.png art/v5/tm/wolf_king-howl.png
$S art/v5/wolf_king-attack-S.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 14.5 --cell 168,124 --despeckle 8 --pick "attack_S:0-3"
$S art/v5/wolf_king-attack-SE.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 12.4 --cell 168,124 --despeckle 8 --pick "attack_SE:0-3"
$S art/v5/wolf_king-attack-E.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 9.6  --cell 168,124 --despeckle 8 --pick "attack_E:0-3"
# NE and N (v7): the old rows reared up into side views. New NE stays a back three-quarter view (a floating crown copy above
# frame 2 is dropped by blob mode); N2 is lighter grey: tone-matched like the walk.
$S art/v7/wolf_king-attack-NE.png --min-h 150 --isolate --out assets/units/wolf_king --scale 8.85 --cell 168,124 --despeckle 8 --pick "attack_NE:0-3"
mkdir -p art/v7/tm && python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/wolf_king-tone.png art/v7/wolf_king-attack-N2.png art/v7/tm/wolf_king-attack-N2.png >/dev/null
$S art/v7/tm/wolf_king-attack-N2.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 11.36 --cell 168,124 --despeckle 8 --pick "attack_N:0-3"
$S art/v5/tm/wolf_king-howl.png --grid 4,2 --out assets/units/wolf_king --scale 6.0 --cell 168,124 --despeckle 8 --pick "howl_S:0-3;howl_E:4-7"
$S art/v5/wolf_king-death.png --grid 4,2 --out assets/units/wolf_king --scale 5.8 --cell 168,124 --pick "death_S:0-3;death_E:4-7"
# Bandit Lord (Boss Concept Art): big armored outlaw leader with fur mantle, red cape and sword, ~72 px (1.25x hero).
$S art/v5/bandit_lord-walk.png --out assets/units/bandit_lord --scale 3.75 --cell 80,88 --pick "$(pick walk)"
# Bandit Lord sword chop: 5-row sheet for S, SE, NE (its E row faced the viewer, its N row barely moved): E and N are
# one-row sheets. In the E sheet frames 3 and 4 touch (sword tip): split_cols.py paints a small gap between them.
python art/v5/split_cols.py art/v5/bandit_lord-attack-E.png art/v5/tm/bandit_lord-attack-E.png 2490,960,2560,1060
$S art/v5/bandit_lord-attack.png --isolate --out assets/units/bandit_lord --scale 4.85 --cell 96,88 --pick "attack_S:0-3;attack_SE:4-7;attack_NE:12-15"
$S art/v5/tm/bandit_lord-attack-E.png --isolate --out assets/units/bandit_lord --scale 14.2 --cell 96,88 --pick "attack_E:0-3"
$S art/v5/bandit_lord-attack-N.png --grid 4,1 --isolate --out assets/units/bandit_lord --scale 14.2 --cell 96,88 --pick "attack_N:0-3"
$S art/v5/bandit_lord-death.png --grid 4,2 --out assets/units/bandit_lord --scale 8.4 --cell 96,88 --pick "death_S:0-3;death_E:4-7"

# ---- Content 6 (2026-11-29, art/v6): knight, berserker, monk, creeps, bosses -- BEGIN v6 ----
# Sources, prompts (art/v6/make_prompts.py) and refs are in art/v6/. Animals, riders and monsters are one sheet per
# direction (8-row sheets lose the facing); scales are picked with art/v6/scale_for.py (front/back views kept a bit lower).
# Knight (Hero Units Concept Sheet): mounted on a pale war horse with a red caparison, ~86 px tall, side view ~63 px long (bigger than the wolf).
# The first N row turned the horse to NE (N2 = straight back view). NE frame 2 lost the caparison: cycle 0, 1, 3, 1.
mkdir -p assets/units/knight
$S art/v6/knight-walk-S.png  --grid 4,1 --isolate --out assets/units/knight --scale 15.1 --cell 120,112 --pick "walk_S:0-3"
$S art/v6/knight-walk-SE.png --grid 4,1 --isolate --out assets/units/knight --scale 14.7 --cell 120,112 --pick "walk_SE:0-3"
$S art/v6/knight-walk-E.png  --grid 4,1 --isolate --out assets/units/knight --scale 12.7 --cell 120,112 --pick "walk_E:0-3"
$S art/v6/knight-walk-NE.png --grid 4,1 --isolate --out assets/units/knight --scale 13.9 --cell 120,112 --pick "walk_NE:0,1,3,1"
$S art/v6/knight-walk-N2.png --grid 4,1 --isolate --out assets/units/knight --scale 14.6 --cell 120,112 --pick "walk_N:0-3"
$S art/v6/knight-walk-NW.png --grid 4,1 --isolate --out assets/units/knight --scale 14.0 --cell 120,112 --pick "walk_NW:0-3"
# Knight charge strike: one row per direction. The first N row turned sideways again; N2 frame 2 also turns, so N is 0, 1, 3, 3.
$S art/v6/knight-attack-S.png  --grid 4,1 --isolate --out assets/units/knight --scale 11.9 --cell 120,112 --despeckle 6 --pick "attack_S:0-3"
$S art/v6/knight-attack-SE.png --grid 4,1 --isolate --out assets/units/knight --scale 12.0 --cell 120,112 --despeckle 6 --pick "attack_SE:0-3"
$S art/v6/knight-attack-E.png  --grid 4,1 --isolate --out assets/units/knight --scale 9.0  --cell 120,112 --despeckle 6 --pick "attack_E:0-3"
$S art/v6/knight-attack-NE.png --grid 4,1 --isolate --out assets/units/knight --scale 11.4 --cell 120,112 --despeckle 6 --pick "attack_NE:0-3"
# attack_N (v7): N2 frame 2 turned the horse sideways; the v7 row keeps the straight back view in all 4 frames.
$S art/v7/knight-attack-N.png --grid 4,1 --isolate --out assets/units/knight --scale 12.6 --cell 120,112 --despeckle 6 --pick "attack_N:0-3"
# Death: both rows of the sheet are side views (row 1 = death_S, row 2 = death_E).
$S art/v6/knight-death.png --grid 4,2 --out assets/units/knight --scale 7.2 --cell 120,112 --pick "death_S:0-3;death_E:4-7"
# Berserker (Hero Units II): big axe fighter with a white fur mantle, ~60 px. The 8-row walk sheet drew S larger (own
# scale) and its NW/W/SW rows face the viewer: NW is its own one-row sheet, W/SW mirror E/SE.
mkdir -p assets/units/berserker
$S art/v6/berserker-walk.png --isolate --out assets/units/berserker --scale 6.3 --cell 88,84 --pick "walk_S:0-3"
$S art/v6/berserker-walk.png --isolate --out assets/units/berserker --scale 5.0 --cell 88,84 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16-19;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
# Monk (Hero Units II): cream pilgrim robe with red crosses, bedroll on the back, wooden cross staff, ~56 px body (~62 with the cross).
mkdir -p assets/units/monk
$S art/v6/monk-walk.png --isolate --out assets/units/monk --scale 4.3 --cell 80,84 --pick "walk_S:0-3"
$S art/v6/monk-walk.png --isolate --out assets/units/monk --scale 4.15 --cell 80,84 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16-19;walk_NW:20-23;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
# Berserker NW: its one-row sheet faced NE again, so it is flipped (own frames, not a mirror of the NE row).
$S art/v6/berserker-walk-NW.png --grid 4,1 --isolate --out assets/units/berserker --scale 19.7 --cell 88,84 --pick "walk_NW:0f,1f,2f,3f"
# Berserker frenzied axe attack (5-row sheet; S frames 2-3 and N frame 3 turn with the swing, N ends on frame 2).
$S art/v6/berserker-attack.png --isolate --out assets/units/berserker --scale 6.0 --cell 88,84 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16,17,18,18"
$S art/v6/berserker-death.png --grid 4,2 --out assets/units/berserker --scale 10.5 --cell 88,84 --pick "death_S:0-3;death_E:4-7"
# Monk staff strike: one row per direction (the 5-row sheet turned every strike into an east lunge).
$S art/v6/monk-attack-S.png  --grid 4,1 --isolate --out assets/units/monk --scale 16.3 --cell 80,84 --pick "attack_S:0-3"
$S art/v6/monk-attack-SE.png --grid 4,1 --isolate --out assets/units/monk --scale 14.5 --cell 80,84 --pick "attack_SE:0-3"
$S art/v6/monk-attack-E.png  --grid 4,1 --isolate --out assets/units/monk --scale 15.5 --cell 80,84 --pick "attack_E:0-3"
$S art/v6/monk-attack-NE.png --grid 4,1 --isolate --out assets/units/monk --scale 16.1 --cell 80,84 --pick "attack_NE:0-3"
# attack_N (v7): the v6 row turned to the right in frames 3-4.
$S art/v7/monk-attack-N.png  --grid 4,1 --isolate --out assets/units/monk --scale 14.1 --cell 80,84 --pick "attack_N:0-3"
# Monk cast = kneeling prayer with a small golden aura ring and a cross of light (5-row sheet).
$S art/v6/monk-cast.png --isolate --out assets/units/monk --scale 5.8 --cell 80,84 --pick "cast_S:0-3;cast_SE:4-7;cast_E:8-11;cast_NE:12-15"
$S art/v6/monk-cast.png --isolate --out assets/units/monk --scale 5.5 --cell 80,84 --pick "cast_N:16-19"
$S art/v6/monk-death.png --grid 4,2 --out assets/units/monk --scale 10.0 --cell 80,84 --pick "death_S:0-3;death_E:4-7"
# ---- v6 creeps ----
# Bandit archer (Mountain Cave Creeps, green-hooded outlaw with a longbow), ~52 px. 8-row walk sheet, all rows usable.
mkdir -p assets/units/bandit_archer
$S art/v6/bandit_archer-walk.png --isolate --out assets/units/bandit_archer --scale 5.0  --cell 88,72 --pick "walk_S:0-3"
$S art/v6/bandit_archer-walk.png --isolate --out assets/units/bandit_archer --scale 4.55 --cell 88,72 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_NW:20-23;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
$S art/v6/bandit_archer-walk.png --isolate --out assets/units/bandit_archer --scale 4.9  --cell 88,72 --pick "walk_N:16-19"
# Bog hag (Swamp Creep Concept): hunched witch with a skull staff, ~52 px with the staff. 8-row walk sheet (W lost the staff: mirrors E).
mkdir -p assets/units/bog_hag
$S art/v6/bog_hag-walk.png --isolate --out assets/units/bog_hag --scale 5.7 --cell 64,64 --pick "walk_S:0-3"
$S art/v6/bog_hag-walk.png --isolate --out assets/units/bog_hag --scale 5.2 --cell 64,64 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16-19;walk_NW:20-23;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
# Forest spirit (Forest Creature Concept): bark and moss humanoid with antlers, ~64-66 px with the antlers. One row per direction.
mkdir -p assets/units/forest_spirit
$S art/v6/forest_spirit-walk-S.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 20.0 --cell 80,76 --pick "walk_S:0-3"
$S art/v6/forest_spirit-walk-SE.png --grid 4,1 --isolate --out assets/units/forest_spirit --scale 19.2 --cell 80,76 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/forest_spirit-walk-E.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 17.5 --cell 80,76 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S art/v6/forest_spirit-walk-NE.png --grid 4,1 --isolate --out assets/units/forest_spirit --scale 18.8 --cell 80,76 --pick "walk_NE:0-3"
$S art/v6/forest_spirit-walk-N.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 19.3 --cell 80,76 --pick "walk_N:0-3"
$S art/v6/forest_spirit-walk-NW.png --grid 4,1 --isolate --out assets/units/forest_spirit --scale 19.1 --cell 80,76 --pick "walk_NW:0-3"
# Drowner (Swamp Creep Concept): hunched drowned corpse, ~50 px. One row per direction (NE came out with chunkier pixels).
mkdir -p assets/units/drowner
$S art/v6/drowner-walk-S.png  --grid 4,1 --isolate --out assets/units/drowner --scale 23.6 --cell 72,80 --pick "walk_S:0-3"
$S art/v6/drowner-walk-SE.png --grid 4,1 --isolate --out assets/units/drowner --scale 24.7 --cell 72,80 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/drowner-walk-E.png  --grid 4,1 --isolate --out assets/units/drowner --scale 23.5 --cell 72,80 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S art/v6/drowner-walk-NE.png --grid 4,1 --isolate --out assets/units/drowner --scale 21.5 --cell 72,80 --pick "walk_NE:0-3"
$S art/v6/drowner-walk-N.png  --grid 4,1 --isolate --out assets/units/drowner --scale 23.6 --cell 72,80 --pick "walk_N:0-3"
$S art/v6/drowner-walk-NW.png --grid 4,1 --isolate --out assets/units/drowner --scale 22.3 --cell 72,80 --pick "walk_NW:0-3"
# Wyvern (Mountain Cave Creeps): flying, drawn airborne (the game draws the ground shadow), side view ~110 px wide (1.6x wolf).
# "walk" = wing-flap flight cycle. The NW sheet faced NE (flipped; blob order skips a faded ghost wing above frame 1).
mkdir -p assets/units/wyvern
$S art/v6/wyvern-walk-S.png  --grid 4,1 --isolate --out assets/units/wyvern --scale 7.8 --cell 176,152 --pick "walk_S:0-3"
$S art/v6/wyvern-walk-SE.png --grid 4,1 --isolate --out assets/units/wyvern --scale 7.6 --cell 176,152 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/wyvern-walk-E.png  --grid 4,1 --isolate --out assets/units/wyvern --scale 6.9 --cell 176,152 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S art/v6/wyvern-walk-NE.png --grid 4,1 --isolate --out assets/units/wyvern --scale 9.0 --cell 176,152 --pick "walk_NE:0-3"
$S art/v6/wyvern-walk-N.png  --grid 4,1 --isolate --out assets/units/wyvern --scale 9.6 --cell 176,152 --pick "walk_N:0-3"
$S art/v6/wyvern-walk-NW.png --isolate --out assets/units/wyvern --scale 8.5 --cell 176,152 --min-h 150 --pick "walk_NW:0f,1f,2f,3f"
# Giant leech (Swamp Creep Concept): crawling worm, side view ~64 x 24 px. S skips blob 2 (a faded ghost copy merged into it);
# the SE sheet came as a 2x2 grid; the NW sheet drew side views, so NW mirrors NE (the worm is symmetric).
mkdir -p assets/units/giant_leech
$S art/v6/giant_leech-walk-S.png  --min-h 120 --isolate --out assets/units/giant_leech --scale 20.5 --cell 88,68 --pick "walk_S:4,5,6,5"
$S art/v6/giant_leech-walk-SE.png --min-h 120 --isolate --out assets/units/giant_leech --scale 21.0 --cell 88,68 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/giant_leech-walk-E.png  --min-h 120 --isolate --out assets/units/giant_leech --scale 10.5 --cell 88,68 --pick "walk_E:4,1,2,3;walk_W:4f,1f,2f,3f"
$S art/v6/giant_leech-walk-NE.png --grid 4,1 --isolate --out assets/units/giant_leech --scale 17.0 --cell 88,68 --pick "walk_NE:0-3;walk_NW:0f,1f,2f,3f"
$S art/v6/giant_leech-walk-N.png  --grid 4,1 --isolate --out assets/units/giant_leech --scale 19.5 --cell 88,68 --pick "walk_N:0-3"
# Toad (Swamp Creep Concept): giant warty toad, side view ~46 x 32 px crouched; "walk" = hop cycle. NW sheet faced NE (flipped).
# The toad sheets came out yellower and lighter than the concept: tone-matched to the concept sprite row.
mkdir -p assets/units/toad art/v6/tm
for d in S SE E NE N NW; do python tools/art/tone_match.py --green --strength 0.8 --ref art/v6/refs/toad-anim.png art/v6/toad-walk-$d.png art/v6/tm/toad-walk-$d.png; done
$S art/v6/tm/toad-walk-S.png  --grid 4,1 --isolate --out assets/units/toad --scale 17.5 --cell 104,72 --pick "walk_S:0-3"
$S art/v6/tm/toad-walk-SE.png --grid 4,1 --isolate --out assets/units/toad --scale 14.3 --cell 104,72 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/tm/toad-walk-E.png  --grid 4,1 --isolate --out assets/units/toad --scale 13.6 --cell 104,72 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S art/v6/tm/toad-walk-NE.png --grid 4,1 --isolate --out assets/units/toad --scale 14.2 --cell 104,72 --pick "walk_NE:0-3"
$S art/v6/tm/toad-walk-N.png  --grid 4,1 --isolate --out assets/units/toad --scale 19.0 --cell 104,72 --pick "walk_N:0-3"
$S art/v6/tm/toad-walk-NW.png --grid 4,1 --isolate --out assets/units/toad --scale 14.5 --cell 104,72 --pick "walk_NW:0f,1f,2f,3f"
# v6 creep attacks: one row per direction; scales from art/v6/fit.py (a neutral frame matched to the walk of that direction).
# All creep/boss attack and cast rows use --register (2026-11-29; rows whose fire or tongue then reaches past the cell get a wider cell): frames were centred on their bounding box, so a fire
# breath, tongue or swing that widened the box made the body jump; now every frame is aligned to the first frame's body
# (x only for walkers, x and y for the flying wyvern).
# Bandit archer bow shot (reuse projectiles/arrow.png). E is v6; S, SE, NE and N are v7 rows (see below).
# v7: S is a real shot at the viewer (bow vertical in front of the chest); SE aims down-right; NE3 was drawn from a grey pose guide
# (the ranger's NE shot) because every NE try turned him to face us; N is mixed from two tries (centered frames only).
$S art/v7/bandit_archer-attack-S.png  --grid 4,1 --isolate --out assets/units/bandit_archer --scale 22.0 --cell 88,72 --register x --pick "attack_S:0-3"
$S art/v7/bandit_archer-attack-SE.png --grid 4,1 --isolate --out assets/units/bandit_archer --scale 21.0 --cell 88,72 --register x --pick "attack_SE:0-3"
$S art/v6/bandit_archer-attack-E.png  --grid 4,1 --isolate --out assets/units/bandit_archer --scale 19.5 --cell 88,72 --register x --pick "attack_E:0-3"
$S art/v7/bandit_archer-attack-NE3.png --grid 4,1 --isolate --out assets/units/bandit_archer --scale 17.3 --cell 88,72 --register x --pick "attack_NE:0-3"
python tools/art/tone_match.py --green --strength 1.0 --ref art/v7/refs/bandit_archer-N-tone.png art/v7/bandit_archer-attack-N3.png art/v7/tm/bandit_archer-attack-N3.png >/dev/null
python art/v7/mix.py art/v7/tm/bandit_archer-attack-N-mix.png art/v7/bandit_archer-attack-N2.png:0 art/v7/tm/bandit_archer-attack-N3.png:1:0.875 art/v7/bandit_archer-attack-N2.png:3 art/v7/bandit_archer-attack-N2.png:0 >/dev/null
$S art/v7/tm/bandit_archer-attack-N-mix.png --grid 4,1 --isolate --despeckle 20 --out assets/units/bandit_archer --scale 17.0 --cell 88,72 --register x --pick "attack_N:0-3"
$S art/v6/bandit_archer-death.png --grid 4,2 --out assets/units/bandit_archer --scale 11.5 --cell 88,72 --pick "death_S:0-3;death_E:4-7"
# Bog hag curse cast (projectile: projectiles/curse_bolt.png).
$S art/v6/bog_hag-attack-S.png  --grid 4,1 --isolate --out assets/units/bog_hag --scale 19.5 --cell 64,64 --register x --pick "attack_S:0-3"
$S art/v6/bog_hag-attack-SE.png --grid 4,1 --isolate --out assets/units/bog_hag --scale 16.4 --cell 64,64 --register x --pick "attack_SE:0-3"
$S art/v6/bog_hag-attack-E.png  --grid 4,1 --isolate --out assets/units/bog_hag --scale 15.9 --cell 64,64 --register x --pick "attack_E:0-3"
$S art/v6/bog_hag-attack-NE.png --grid 4,1 --isolate --out assets/units/bog_hag --scale 18.5 --cell 64,64 --register x --pick "attack_NE:0-3"
$S art/v6/bog_hag-attack-N.png  --grid 4,1 --isolate --out assets/units/bog_hag --scale 18.3 --cell 64,64 --register x --pick "attack_N:0-3"
$S art/v6/bog_hag-death.png --grid 4,2 --out assets/units/bog_hag --scale 11.2 --cell 64,64 --pick "death_S:0-3;death_E:4-7"
# Forest spirit green bolt cast (projectile: projectiles/spirit_bolt.png).
$S art/v6/forest_spirit-attack-S.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 19.3 --cell 80,76 --despeckle 4 --register x --pick "attack_S:0-3"
$S art/v6/forest_spirit-attack-SE.png --grid 4,1 --isolate --out assets/units/forest_spirit --scale 16.6 --cell 80,76 --despeckle 4 --register x --pick "attack_SE:0-3"
$S art/v6/forest_spirit-attack-E.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 16.4 --cell 80,76 --despeckle 4 --register x --pick "attack_E:0-3"
$S art/v6/forest_spirit-attack-NE.png --grid 4,1 --isolate --out assets/units/forest_spirit --scale 17.5 --cell 80,76 --despeckle 4 --register x --pick "attack_NE:0-3"
$S art/v6/forest_spirit-attack-N.png  --grid 4,1 --isolate --out assets/units/forest_spirit --scale 18.3 --cell 80,76 --despeckle 4 --register x --pick "attack_N:0-3"
$S art/v6/forest_spirit-death.png --grid 4,2 --out assets/units/forest_spirit --scale 11.0 --cell 80,76 --pick "death_S:0-3;death_E:4-7"
# Drowner claw attack. E frame 2 has drawn motion lines (despeckled); the N sheet has two faded ghosts above (blobs 1, 2: skipped).
# S, NE, N (v7): the v6 rows lunged sideways (E profile). The new S sheet has faded ghost heads above frames 1-2 (blobs 0, 1, 3: skipped).
$S art/v7/drowner-attack-S.png  --min-h 120 --isolate --out assets/units/drowner --scale 16.7 --cell 72,80 --despeckle 8 --register x --pick "attack_S:2,4,5,6"
$S art/v6/drowner-attack-SE.png --grid 4,1 --isolate --out assets/units/drowner --scale 17.2 --cell 72,80 --despeckle 8 --register x --pick "attack_SE:0-3"
$S art/v6/drowner-attack-E.png  --grid 4,1 --isolate --out assets/units/drowner --scale 16.8 --cell 96,80 --despeckle 8 --register x --pick "attack_E:0-3"
$S art/v7/drowner-attack-NE.png --grid 4,1 --isolate --out assets/units/drowner --scale 16.6 --cell 72,80 --despeckle 8 --register x --pick "attack_NE:0-3"
$S art/v7/drowner-attack-N.png  --grid 4,1 --isolate --out assets/units/drowner --scale 16.7 --cell 72,80 --despeckle 8 --register x --pick "attack_N:0-3"
$S art/v6/drowner-death.png --grid 4,2 --out assets/units/drowner --scale 12.9 --cell 72,80 --pick "death_S:0-3;death_E:4-7"
# Wyvern fire breath (short flame drawn on the sprite; projectile/cone: projectiles/fire_breath.png). Death: falls and lies on the ground.
# S and NE (v7): the v6 S row turned the head to the right (fire sideways), its NE row ended facing NW.
# Its frame 0 (wings thrown wide) is drawn much bigger than the rest: the cycle is 3, 1, 2, 3.
$S art/v7/wyvern-attack-S.png  --min-h 120 --isolate --out assets/units/wyvern --scale 8.0 --cell 176,152 --despeckle 6 --register xy --pick "attack_S:3,1,2,3"
$S art/v6/wyvern-attack-SE.png --grid 4,1 --isolate --out assets/units/wyvern --scale 7.7 --cell 176,152 --despeckle 6 --register xy --pick "attack_SE:0-3"
$S art/v6/wyvern-attack-E.png  --grid 4,1 --isolate --out assets/units/wyvern --scale 6.8 --cell 176,152 --despeckle 6 --register xy --pick "attack_E:0-3"
$S art/v7/wyvern-attack-NE.png --grid 4,1 --isolate --out assets/units/wyvern --scale 9.5 --cell 176,152 --despeckle 6 --register xy --pick "attack_NE:0-3"
$S art/v6/wyvern-attack-N.png  --grid 4,1 --isolate --out assets/units/wyvern --scale 9.1 --cell 176,152 --despeckle 6 --register xy --pick "attack_N:0-3"
$S art/v6/wyvern-death.png --grid 4,2 --out assets/units/wyvern --scale 5.6 --cell 176,152 --pick "death_S:0-3;death_E:4-7"
# Giant leech bite. The E sheet came with two rows plus faded ghosts; its first frame merged both rows, so E is 1, 4, 5, 6.
$S art/v6/giant_leech-attack-S.png  --grid 4,1 --isolate --out assets/units/giant_leech --scale 20.7 --cell 88,68 --register x --pick "attack_S:0-3"
$S art/v6/giant_leech-attack-SE.png --grid 4,1 --isolate --out assets/units/giant_leech --scale 11.3 --cell 112,68 --register x --pick "attack_SE:0-3"
$S art/v6/giant_leech-attack-E.png  --min-h 120 --isolate --out assets/units/giant_leech --scale 10.6 --cell 88,68 --register x --pick "attack_E:1,4,5,6"
$S art/v6/giant_leech-attack-NE.png --grid 4,1 --isolate --out assets/units/giant_leech --scale 14.9 --cell 88,68 --register x --pick "attack_NE:0-3"
$S art/v6/giant_leech-attack-N.png  --grid 4,1 --isolate --out assets/units/giant_leech --scale 20.6 --cell 88,68 --register x --pick "attack_N:0-3"
$S art/v6/giant_leech-death.png --grid 4,2 --out assets/units/giant_leech --scale 12.0 --cell 88,68 --pick "death_S:0-3;death_E:4-7"
# Toad tongue lash (tone-matched like the walk). S, SE and E sheets came with extra rows, NE with ghosts above: picked blobs.
for f in attack-S attack-SE attack-E attack-NE attack-N death; do python tools/art/tone_match.py --green --strength 0.8 --ref art/v6/refs/toad-anim.png art/v6/toad-$f.png art/v6/tm/toad-$f.png; done
$S art/v6/tm/toad-attack-S.png  --min-h 120 --isolate --out assets/units/toad --scale 16.5 --cell 104,72 --register feet --pick "attack_S:0-3"
$S art/v6/tm/toad-attack-SE.png --min-h 120 --isolate --out assets/units/toad --scale 12.9 --cell 136,72 --register x --pick "attack_SE:0,1,2,6"
$S art/v6/tm/toad-attack-E.png  --min-h 120 --isolate --out assets/units/toad --scale 13.2 --cell 104,72 --register x --pick "attack_E:4-7"
$S art/v6/tm/toad-attack-NE.png --min-h 120 --isolate --out assets/units/toad --scale 16.7 --cell 104,72 --register x --pick "attack_NE:2-5"
$S art/v6/tm/toad-attack-N.png  --grid 4,1 --isolate --out assets/units/toad --scale 19.4 --cell 104,72 --register x --pick "attack_N:0-3"
$S art/v6/tm/toad-death.png --grid 4,2 --out assets/units/toad --scale 13.5 --cell 104,72 --pick "death_S:0-3;death_E:4-7"
# v6 projectiles (hand-placed pixels): spirit_bolt (forest spirit), curse_bolt (bog hag), fire_breath (wyvern/dragon cone).
python art/v6/make_bolts.py assets/units/projectiles
# ---- v6 bosses ----
# Bone Abbot (Creeps - Bone Abbot and Bog Mother): undead cleric with a bell staff, ~112 px with the staff (2x hero).
# One row per direction; the model kept turning his robe to the front: the SE row is a slight turn, E is a three-quarter
# view, and three NE/NW retries (E2/NE2/NW2 with a warrior template, E3/NE3/NW3 with a priestess template) gave only one usable
# back three-quarter row (NE3). v7 replaced NE and NW (see below).
mkdir -p assets/units/bone_abbot
$S art/v6/bone_abbot-walk-S.png   --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.25 --cell 136,140 --pick "walk_S:0-3"
$S art/v6/bone_abbot-walk-SE.png  --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.25 --cell 136,140 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/bone_abbot-walk-E.png   --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.3  --cell 136,140 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
# NE/NW (v7): the first v7 tries mixed NE and NW frames; the two good frames of each facing (refs/abbot-NE-pair.png,
# refs/abbot-NW-pair.png) were the reference for NE2/NW2: 4-frame cycles, NW is a real back three-quarter view to the upper left.
$S art/v7/bone_abbot-walk-NE2.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.1 --cell 136,140 --despeckle 8 --pick "walk_NE:0-3"
$S art/v7/bone_abbot-walk-NW2.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.1 --cell 136,140 --despeckle 8 --pick "walk_NW:0-3"
$S art/v6/bone_abbot-walk-N.png   --grid 4,1 --isolate --out assets/units/bone_abbot --scale 11.2  --cell 136,140 --pick "walk_N:0-3"
# Bog Mother (same sheet): huge mossy swamp matriarch, ~108 px. N and NW redone (N2 straight back view; NW2 faced NE: flipped).
mkdir -p assets/units/bog_mother
$S art/v6/bog_mother-walk-S.png   --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.1 --cell 136,140 --pick "walk_S:0-3"
$S art/v6/bog_mother-walk-SE.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.3 --cell 136,140 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/bog_mother-walk-E.png   --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.7 --cell 136,140 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
$S art/v6/bog_mother-walk-NE.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.5 --cell 136,140 --pick "walk_NE:0-3"
$S art/v6/bog_mother-walk-N2.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.3 --cell 136,140 --pick "walk_N:0-3"
$S art/v6/bog_mother-walk-NW2.png --grid 4,1 --isolate --out assets/units/bog_mother --scale 11.1 --cell 136,140 --pick "walk_NW:0f,1f,2f,3f"
# Three-headed dragon (Boss Concept Art): huge four-legged dragon, side view ~230 px long, front view ~178 px tall. Cell 256x208.
# SE and E2 sheets came with two rows (row 1 used). The NE sheet drew frame 0 as NE and frames 1-3 as NW (used for NW);
# NE is a v7 row (art/v7) drawn from those NW frames flipped as the facing template.
mkdir -p assets/units/three_headed_dragon
# SE and NE sheets came out lighter/greyer: tone-matched to the E walk (keyed copy in refs/dragon-tone.png).
for f in walk-SE walk-NE; do python tools/art/tone_match.py --green --strength 1.0 --ref art/v6/refs/dragon-tone.png art/v6/three_headed_dragon-$f.png art/v6/tm/three_headed_dragon-$f.png; done
$S art/v6/three_headed_dragon-walk-S.png   --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 6.6 --cell 256,224 --pick "walk_S:0-3"
$S art/v6/tm/three_headed_dragon-walk-SE.png  --min-h 150 --isolate --out assets/units/three_headed_dragon --scale 3.9 --cell 256,224 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v6/three_headed_dragon-walk-E2.png  --min-h 150 --isolate --out assets/units/three_headed_dragon --scale 3.4 --cell 256,224 --pick "walk_E:0-3;walk_W:0f,1f,2f,3f"
# walk_NE (v7): the old NE came from the NW sheet (a near-side view); the v7 row is a real back three-quarter view up-right.
$S art/v7/three_headed_dragon-walk-NE.png  --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 5.3 --cell 256,224 --pick "walk_NE:0-3"
$S art/v6/three_headed_dragon-walk-N.png   --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 6.6 --cell 256,224 --pick "walk_N:0-3"
$S art/v6/tm/three_headed_dragon-walk-NE.png  --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 5.4 --cell 256,224 --pick "walk_NW:1,2,3,2"
# Boss attacks/casts/deaths: one row per direction (cast: S and E rows), scales from art/v6/fit.py.
# Bone Abbot: staff strike; cast = raise dead (pale green ring at his feet, glowing staff head); death leaves robes and bones.
$S art/v6/bone_abbot-attack-S.png  --grid 4,1 --isolate --out assets/units/bone_abbot --scale 8.7  --cell 136,140 --register x --pick "attack_S:0-3"
$S art/v6/bone_abbot-attack-SE.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 10.3 --cell 136,140 --register x --pick "attack_SE:0-3"
$S art/v6/bone_abbot-attack-E.png  --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.1  --cell 136,140 --register x --pick "attack_E:0-3"
$S art/v6/bone_abbot-attack-NE.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.75 --cell 136,140 --register x --pick "attack_NE:0-3"
# attack_N (v7): the v6 row turned to the right in frames 2-3.
$S art/v7/bone_abbot-attack-N.png  --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.2 --cell 136,140 --register x --pick "attack_N:0-3"
# attack_NW (v7): two tries both struck toward the upper right again; the first is flipped (own frames, not a mirror of attack_NE).
$S art/v7/bone_abbot-attack-NW.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.8 --cell 136,140 --despeckle 8 --register x --pick "attack_NW:0f,1f,2f,3f"
$S art/v6/bone_abbot-cast-S.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.3 --cell 136,140 --register x --pick "cast_S:0-3"
$S art/v6/bone_abbot-cast-E.png --grid 4,1 --isolate --out assets/units/bone_abbot --scale 9.9 --cell 136,140 --register x --pick "cast_E:0-3"
$S art/v6/bone_abbot-death.png --grid 4,2 --out assets/units/bone_abbot --scale 5.7 --cell 136,140 --pick "death_S:0-3;death_E:4-7"
# Bog Mother: claw swipe; cast = birthing/summon (arms spread, slime pool at her feet).
$S art/v6/bog_mother-attack-S.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 10.5 --cell 136,140 --register x --pick "attack_S:0-3"
$S art/v6/bog_mother-attack-SE.png --grid 4,1 --isolate --out assets/units/bog_mother --scale 10.0 --cell 136,140 --register x --pick "attack_SE:0-3"
$S art/v6/bog_mother-attack-E.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 9.4  --cell 136,140 --register x --pick "attack_E:0-3"
$S art/v6/bog_mother-attack-NE.png --grid 4,1 --isolate --out assets/units/bog_mother --scale 9.0  --cell 136,140 --register x --pick "attack_NE:0-3"
# attack_N (v7): the v6 row turned to the left in frames 2-3.
$S art/v7/bog_mother-attack-N.png  --grid 4,1 --isolate --out assets/units/bog_mother --scale 9.2  --cell 136,140 --register x --pick "attack_N:0-3"
$S art/v6/bog_mother-cast-S.png --grid 4,1 --isolate --out assets/units/bog_mother --scale 10.1 --cell 136,140 --register x --pick "cast_S:0-3"
$S art/v6/bog_mother-cast-E.png --grid 4,1 --isolate --out assets/units/bog_mother --scale 9.3  --cell 136,140 --register x --pick "cast_E:0-3"
$S art/v6/bog_mother-death.png --grid 4,2 --out assets/units/bog_mother --scale 6.0 --cell 136,140 --pick "death_S:0-3;death_E:4-7"
# Dragon fire breath (middle head breathes; flame drawn on the sprite, projectiles/fire_breath.png for the cone). SE and E
# sheets came with two rows: SE row 1 (row 2 idle; its flame touched the next wing: split_cols.py paints a gap), E row 2.
$S art/v6/three_headed_dragon-attack-S.png  --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 6.7 --cell 256,224 --despeckle 8 --register x --pick "attack_S:0-3"
python art/v5/split_cols.py art/v6/three_headed_dragon-attack-SE.png art/v6/tm/three_headed_dragon-attack-SE.png 2418,372,2438,450 2492,200,2502,430
$S art/v6/tm/three_headed_dragon-attack-SE.png --min-h 150 --isolate --out assets/units/three_headed_dragon --scale 3.7 --cell 320,224 --despeckle 8 --register x --pick "attack_SE:0-3"
$S art/v6/three_headed_dragon-attack-E.png  --min-h 150 --isolate --out assets/units/three_headed_dragon --scale 3.5 --cell 320,224 --despeckle 8 --register x --pick "attack_E:3-6"
# attack_NE (v7): back three-quarter view like the new walk_NE (the old row matched the near-side view); NW mirrors it.
$S art/v7/three_headed_dragon-attack-NE.png --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 5.35 --cell 256,224 --despeckle 8 --register x --pick "attack_NE:0-3"
$S art/v6/three_headed_dragon-attack-N.png  --grid 4,1 --isolate --out assets/units/three_headed_dragon --scale 6.8 --cell 256,224 --despeckle 8 --register x --pick "attack_N:0-3"
$S art/v6/three_headed_dragon-death.png --min-h 150 --isolate --out assets/units/three_headed_dragon --scale 3.3 --cell 256,224 --pick "death_S:0-3;death_E:4-7"

# ---- Wolf Queen (2026-11-30, art/wolf_queen/) ----
OUT=assets/units/wolf_queen sh art/wolf_queen/export.sh
