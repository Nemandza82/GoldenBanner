"""A/B balance isolation: the same bot batch on a SNAPSHOT copy of the project, once as it is
("base") and once per variant with ONE change reverted. The real project is never touched.

    python -X utf8 tools/tests/ab_runs.py --snapshot <copy of the project> --map howling_hills --games 4 \
        --variants base,raider_aggro,tower_prio,income,waves,size,gold [--style default]

Make the snapshot first (robocopy / cp of the project without art/, build/, .git/, docs/), so the
runs see one fixed state of the game even while other agents edit it. Each variant restores the
snapshot's files, applies its patch (exact text replace; a patch that no longer applies FAILS
loudly), runs tools/tests/bot_batch.py --root <snapshot>, then restores the files.
Variants describe what changed recently (HH, 2026-12-01); add new ones to VARIANTS.
Results: one .jsonl per variant next to the snapshot; the summary prints wins, fallen
min/avg/max, minutes of the deaths and the killers per variant.
"""
from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent

# name: [(file, old, new), ...]   (old text must exist exactly once)
VARIANTS: dict[str, list[tuple[str, str, str]]] = {
    "base": [],
    # Raiders turned on heroes only within 45 px (RAIDER_AGGRO) and a hero did not pull a monster off
    # a building at once (before ed77dad).
    "raider_aggro": [
        ("scripts/monster.gd", '\tvar aggro: float = def["aggro"]\n', '\tvar aggro: float = 45.0 if raider else def["aggro"]\n'),
        ("scripts/monster.gd", "\tif t is Hero and not (valid(target) and target is Hero):\n\t\turgent = true\n", ""),
    ],
    # Towers were not preferred among building targets (before f2dfb93).
    "tower_prio": [("scripts/config.gd", "const MONSTER_TOWER_PRIORITY := 3.0", "const MONSTER_TOWER_PRIORITY := 1.0")],
    # Castle income 3 / 5 / 8 (before ed77dad).
    "income": [
        ("scripts/config.gd", '"max_hp": 2000.0, "income": 4, "requires_buildings"', '"max_hp": 2000.0, "income": 5, "requires_buildings"'),
        ("scripts/config.gd", '"max_hp": 2600.0, "income": 5, "requires_buildings"', '"max_hp": 2600.0, "income": 8, "requires_buildings"'),
    ],
    # HH map size 53 x 30 (before ed77dad; "S" then, "XS" since the 2026-12-01 size ladder).
    "size": [("scripts/mapgen/campaign/howling_hills.gd", '"sizes": ["S"],', '"sizes": ["XS"],')],
    # HH starting gold 480 (before the common 550).
    "gold": [("scripts/maps/howling_hills.gd", '\t\t"max_castle_level": 2,\n', '\t\t"starting_gold": 480,\n\t\t"max_castle_level": 2,\n')],
    # "waves": the old HH wave table (before ed77dad) is put in by old_waves() below.
    "waves": [],
}


def old_waves(root: Path) -> tuple[str, str, str]:
    """The HH "waves" block of commit ed77dad^ in place of the current one."""
    repo = HERE.parent.parent
    old = subprocess.run(["git", "show", "ed77dad^:scripts/maps/howling_hills.gd"], cwd=repo, capture_output=True,
                         text=True, encoding="utf-8").stdout
    cur = (root / "scripts/maps/howling_hills.gd").read_text(encoding="utf-8")

    def block(s: str) -> str:
        i = s.index('\t\t"waves": {')
        j = s.index('\t\t"grace_period"', i)
        return s[i:j]
    return ("scripts/maps/howling_hills.gd", block(cur), block(old))


def apply(root: Path, patches: list[tuple[str, str, str]]) -> dict[str, str]:
    saved: dict[str, str] = {}
    for f, old, new in patches:
        p = root / f
        text = saved.get(f) or p.read_text(encoding="utf-8")
        saved.setdefault(f, text)
        cur = p.read_text(encoding="utf-8")
        if cur.count(old) != 1:
            raise SystemExit(f"patch does not apply ({cur.count(old)} matches) in {f}: {old[:60]!r}")
        p.write_text(cur.replace(old, new), encoding="utf-8")
    return saved


def restore(root: Path, saved: dict[str, str]) -> None:
    for f, text in saved.items():
        (root / f).write_text(text, encoding="utf-8")


def report(name: str, recs: list[dict]) -> str:
    if not recs:
        return f"{name:14} no games"
    wins = [r for r in recs if r.get("result") == "victory"]
    fallen = [int(r.get("fallen", 0)) for r in recs]
    mins = sorted(int(t // 60) for r in recs for t in r.get("deaths", []))
    hist: dict[int, int] = {}
    for m in mins:
        hist[m] = hist.get(m, 0) + 1
    killers: dict[str, int] = {}
    for r in recs:
        for k, v in (r.get("killers") or {}).items():
            killers[k] = killers.get(k, 0) + int(v)
    dur = int(statistics.median([int(r["duration"]) for r in recs]))
    return (f"{name:14} wins {len(wins)}/{len(recs)}  fallen {min(fallen)}/{statistics.mean(fallen):.1f}/{max(fallen)}  "
            f"median time {dur // 60}:{dur % 60:02d}  deaths by minute {dict(sorted(hist.items()))}  killers {killers}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--snapshot", required=True)
    ap.add_argument("--map", default="howling_hills")
    ap.add_argument("--games", type=int, default=4)
    ap.add_argument("--style", default="default")
    ap.add_argument("--seed-base", type=int, default=200)
    ap.add_argument("--variants", default=",".join(VARIANTS))
    ap.add_argument("--only-report", action="store_true")
    a = ap.parse_args()
    root = Path(a.snapshot)
    lines = []
    for name in a.variants.split(","):
        out = root / f"ab_{a.map}_{a.style}_{name}.jsonl"
        if not a.only_report:
            patches = list(VARIANTS[name]) + ([old_waves(root)] if name == "waves" else [])
            saved = apply(root, patches)
            try:
                out.unlink(missing_ok=True)
                print(f"=== {name}", flush=True)
                subprocess.run([sys.executable, "-X", "utf8", str(HERE / "bot_batch.py"), "--root", str(root), "--maps", a.map,
                                "--styles", a.style, "--games", str(a.games), "--seed-base", str(a.seed_base),
                                "--out", str(out)], check=False)
            finally:
                restore(root, saved)
        recs = [json.loads(l) for l in out.read_text(encoding="utf-8").splitlines() if l.strip()] if out.exists() else []
        lines.append(report(name, recs))
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
