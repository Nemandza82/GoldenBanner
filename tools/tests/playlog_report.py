"""The player's own games (play log) next to the bot numbers.

    python -X utf8 tools/tests/playlog_report.py                      # the play log, all maps
    python -X utf8 tools/tests/playlog_report.py --bot <results.jsonl> # + bot batch results side by side
    python -X utf8 tools/tests/playlog_report.py --list               # one line per logged game

The game appends one JSON record per match the player plays from the menus (GameRecord,
scripts/game_record.gd) to user://playlog/<yyyy-mm>.jsonl; on Windows that is
%APPDATA%/Godot/app_userdata/Golden Banner/playlog/. Bot, probe, test and headless runs never
write there. Leaving a match (Save & Quit, menus, closing the window) writes the part played
("left_suspended" / "left"); a resumed match starts a new record from the resume ("resumed").
Summary tables: tools/tests/bot_batch.py (same columns; the player's rows are "igrač").
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bot_batch import summarize  # noqa: E402


def playlog_dir() -> Path:
    return Path(os.environ.get("APPDATA", "")) / "Godot" / "app_userdata" / "Golden Banner" / "playlog"


def load(paths: list[Path]) -> list[dict]:
    out = []
    for p in paths:
        for line in p.read_text(encoding="utf-8").splitlines():
            if line.strip():
                try:
                    out.append(json.loads(line))
                except json.JSONDecodeError:
                    pass
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description="the player's games (play log) vs the bot")
    ap.add_argument("--dir", default="", help="play log folder (default: the game's user folder)")
    ap.add_argument("--bot", default="", help="bot results .jsonl (tools/tests/bot_batch.py) to show next to them")
    ap.add_argument("--list", action="store_true", help="one line per logged game")
    ap.add_argument("--markdown", action="store_true")
    ap.add_argument("--finished", action="store_true", help="only games that ended (victory / defeat)")
    a = ap.parse_args()
    d = Path(a.dir) if a.dir else playlog_dir()
    files = sorted(d.glob("*.jsonl")) if d.exists() else []
    recs = load(files)
    if a.finished:
        recs = [r for r in recs if r.get("result") in ("victory", "defeat")]
    print(f"play log: {d} ({len(files)} files, {len(recs)} games)")
    if a.list:
        for r in recs:
            print(f"  {r.get('started', '?')}  {r.get('map', '?'):14} {r.get('result', '?'):15} "
                  f"{int(r.get('duration', 0)) // 60:3d} min  fallen {r.get('fallen', 0):2}  recruited {r.get('recruited', 0):2}  "
                  f"max lv {r.get('max_hero_level', 0)}  castle Lv{r.get('castle_level', 1)}  waves {r.get('waves', 0)}"
                  + ("  (resumed)" if r.get("resumed") else ""))
    if a.bot:
        recs += load([Path(a.bot)])
    if recs:
        print()
        print(summarize(recs, a.markdown))
    else:
        print("no games logged yet")
    return 0


if __name__ == "__main__":
    sys.exit(main())
