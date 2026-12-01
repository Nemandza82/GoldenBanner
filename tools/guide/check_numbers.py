"""Guide numbers check: the guide (build_guide.py) recomputes game formulas in Python
(hero_curve, boss_block, monster_at) and reads constants with its own config.gd parser. This runs the game's own versions headless
(tools/guide/dump_numbers.tscn) and FAILS on any difference, so a formula changed in Config /
Monster cannot drift away from the guide unnoticed.

Run (after changing Config.hero_curve / boss_block, Monster.setup, ENEMIES or HEROES, and before
rebuilding the guide):
    python -X utf8 tools/guide/check_numbers.py
Prints "GUIDE NUMBERS OK" or "GUIDE NUMBERS FAIL (n differences)" (exit code 1).
"""
from __future__ import annotations

import glob
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))

import build_guide as G  # noqa: E402  (reads Config the way the guide does)

REL_TOL = 1e-4


def godot_exe() -> str:
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    pat = os.path.expandvars(r"%LOCALAPPDATA%/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/godot_console.exe")
    hits = glob.glob(pat)
    if not hits:
        sys.exit("Godot not found: set GODOT=<path to godot_console.exe>")
    return hits[0]


def dump() -> dict:
    out = Path(tempfile.gettempdir()) / "guide_numbers_dump.json"
    if out.exists():
        out.unlink()
    # --quit-after: Godot exits even when the dump scene fails to compile (it would wait forever).
    try:
        subprocess.run([godot_exe(), "--headless", "--path", str(ROOT), "--quit-after", "3000",
                        "res://tools/guide/dump_numbers.tscn", "--", f"--out={out.as_posix()}"],
                       check=False, capture_output=True, timeout=300)
    except subprocess.TimeoutExpired:
        sys.exit("GUIDE NUMBERS FAIL: the Godot dump timed out")
    if not out.exists():
        sys.exit("GUIDE NUMBERS FAIL: the Godot dump did not run (script error?)")
    data = json.loads(out.read_text(encoding="utf-8"))
    out.unlink()
    return data


def same(a: float, b: float) -> bool:
    return abs(float(a) - float(b)) <= REL_TOL * max(1.0, abs(float(a)), abs(float(b)))


def main() -> int:
    d = dump()
    fails: list[str] = []
    checked = 0
    for cls, per in d["hero_curve"].items():
        for lvl, gd in per.items():
            py = G.hero_curve(cls, int(lvl))
            for key in ("hp", "dps"):
                checked += 1
                if not same(gd[key], py[key]):
                    fails.append(f"hero_curve {cls} Lv{lvl} {key}: game {gd[key]} guide {py[key]}")
    for kind, per in d["boss_block"].items():
        for size, gd in per.items():
            py = G.boss_block(kind, size)
            if not gd or not py:
                checked += 1
                if bool(gd) != bool(py):
                    fails.append(f"boss_block {kind} {size}: game {gd} guide {py}")
                continue
            for key in ("max_hp", "damage", "xp", "gold", "summon_level"):
                checked += 1
                if not same(gd[key], py[key]):
                    fails.append(f"boss_block {kind} {size} {key}: game {gd[key]} guide {py[key]}")
    for kind, per in d["monster_at"].items():
        for lvl, gd in per.items():
            py = G.monster_at(kind, int(lvl))
            for key in ("hp", "damage", "armor"):
                checked += 1
                if not same(gd[key], py[key]):
                    fails.append(f"monster_at {kind} Lv{lvl} {key}: game {gd[key]} guide {py[key]}")
    for name, gd in d.get("consts", {}).items():
        checked += 1
        py = G.C.get(name)
        if py is None or not same(gd, py):
            fails.append(f"const {name}: game {gd} guide parser {py}")
    for f in fails[:40]:
        print("  " + f)
    if fails:
        print(f"GUIDE NUMBERS FAIL ({len(fails)} differences of {checked} values)")
        return 1
    print(f"GUIDE NUMBERS OK ({checked} values)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
