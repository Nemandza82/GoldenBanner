#!/usr/bin/env bash
# Re-exports the UI icons (bounty flag, gold, swords) from art/ui/src/icons.png into assets/ui/.
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
$S art/ui/src/icons.png --out assets/ui --tight --min-h 20 --scale 8 --pick "bounty_flag:0"
$S art/ui/src/icons.png --out assets/ui --tight --min-h 20 --scale 6 --pick "gold:1;swords:3"
