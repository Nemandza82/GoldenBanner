"""Bot balance batches: N autoplay games per map per bot style, then one summary table.

    python -X utf8 tools/tests/bot_batch.py --maps green_valley,howling_hills --styles default,human --games 5
    python -X utf8 tools/tests/bot_batch.py --from <results.jsonl>        # summarize earlier runs only
    python -X utf8 tools/tests/bot_batch.py ... --markdown                # tables as Markdown (docs)

What varies between the games of one map: the GAMEPLAY RNG (combat rolls, hero / monster AI
choices, spawn offsets, names, the Monastery order the bot picks), seeded per game with
--play-seed=<base+i>. Campaign LAYOUTS are curated (template "seeds"), so every game of a campaign
map is played on the same layout by design; random (skirmish) maps would vary the layout with --seed.
Determinism: by default Godot runs with --fixed-fps 60 (every frame is exactly 1/60 s of game time,
the same step as normal play, as fast as the CPU allows): the same map + style + play seed gives the
SAME game (records identical, checked 2026-12-01). With --fixed-fps 0 --speed 8 (real-time frame
deltas) the same seed gave win / defeat / win on GV: use that only for quick looks.

Each game writes one JSON record (GameRecord, scripts/game_record.gd) to the results file; the
summary per map x style gives wins, game time, FALLEN HEROES per game (min/avg/max, and of the won
games), max hero level, and the tempo: when castle Lv2 / Lv3 and each building / hero class the map
introduces became allowed, affordable and built (median seconds). A row whose wins come with
~0 fallen heroes is flagged "PRELAKO" (too easy, CLAUDE.md rule).

Balance runs never change the game: they only measure. At most 3 Godot processes (-j, default 1).
"""
from __future__ import annotations

import argparse
import json
import os
import statistics
import subprocess
import sys
import tempfile
import time
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_tests import ROOT, _kill_tree, godot_exe  # noqa: E402

CAMPAIGN = ["green_valley", "howling_hills", "spider_woods", "troll_bridge",
            "gallows_hill", "wolfvale", "stonebridge", "kings_rest"]
STYLES = ["default", "thrifty", "aggressive", "human"]
_lock = threading.Lock()
PROJECT = [ROOT]  # --root: a copy of the project (A/B runs on a patched snapshot)
TOO_EASY_FALLEN = 0.5   # wins with fewer fallen heroes than this per game on average: "prelako"


FIXED_FPS = [0]  # --fixed-fps N: Godot steps the game by exactly 1/N s per frame (no real-time deltas)


def run_game(map_id: str, style: str, play_seed: int, out: Path, speed: int, limit: int, timeout: int) -> str:
    """One game; its record goes to its own file first (parallel games never share a file)."""
    one = out.with_name(f"{out.stem}_{map_id}_{style}_{play_seed}.json")
    one.unlink(missing_ok=True)
    cmd = [godot_exe(), "--headless", "--path", str(PROJECT[0])] + (["--fixed-fps", str(FIXED_FPS[0])] if FIXED_FPS[0] else []) + ["--", f"--map={map_id}", "--autoplay",
           f"--speed={speed}", f"--play-seed={play_seed}", f"--bot-style={style}", f"--time-limit={limit}",
           f"--result-json={one.as_posix()}"]
    p = subprocess.Popen(cmd, cwd=PROJECT[0], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                         encoding="utf-8", errors="replace")
    try:
        text, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        _kill_tree(p)
        try:
            text, _ = p.communicate(timeout=20)
        except subprocess.TimeoutExpired:
            text = ""
        log = out.with_name(f"{out.stem}_{map_id}_{style}_{play_seed}_KILLED.log")
        log.write_text(chr(10).join((text or "").splitlines()[-200:]), encoding="utf-8")
        return f"{map_id} {style} seed {play_seed}: KILLED after {timeout} s (last lines: {log})"
    err = next((l for l in text.splitlines() if "SCRIPT ERROR" in l), "")
    if one.exists() and err:
        one.unlink()  # (a game with a script error is not a balance number: dropped, re-run it)
    if one.exists():
        with _lock, open(out, "a", encoding="utf-8") as f:
            f.write(one.read_text(encoding="utf-8").strip() + chr(10))
        one.unlink()
    res = next((l for l in text.splitlines() if "RESULT:" in l), "no RESULT line")
    short = res[res.find("RESULT:"):][:60] if "RESULT:" in res else res
    return f"{map_id} {style} seed {play_seed}: {short}" + (f"  [DROPPED: {err.strip()[:120]}]" if err else "")


def med(xs: list[float]) -> str:
    xs = [x for x in xs if x is not None and x >= 0]
    return f"{statistics.median(xs):.0f}" if xs else "-"


def tfield(recs: list[dict], path: list[str]) -> list[float]:
    out = []
    for r in recs:
        v = r
        for k in path:
            v = v.get(k, {}) if isinstance(v, dict) else {}
        out.append(float(v) if isinstance(v, (int, float)) else -1)
    return out


def fmt_mm(s: str) -> str:
    if s == "-":
        return "-"
    v = int(float(s))
    return f"{v // 60}:{v % 60:02d}"


def summarize(recs: list[dict], markdown: bool) -> str:
    groups: dict[tuple[str, str], list[dict]] = {}
    for r in recs:
        groups.setdefault((r.get("map", "?"), r.get("bot_style", "") or ("igrač" if r.get("source") == "player" else "default")), []).append(r)
    lines: list[str] = []
    sep = " | "

    def row(cells: list[str]) -> None:
        lines.append(("| " + sep.join(cells) + " |") if markdown else "  ".join(f"{c:>10}" if i else f"{c:<28}" for i, c in enumerate(cells)))

    head = ["map / style", "games", "wins", "win time", "fallen min/avg/max", "fallen in wins", "max hero lv", "flag"]
    row(head)
    if markdown:
        row(["---"] * len(head))
    order = {m: i for i, m in enumerate(CAMPAIGN)}
    keys = sorted(groups, key=lambda k: (order.get(k[0], 99), k[0], STYLES.index(k[1]) if k[1] in STYLES else -1))
    for key in keys:
        g = groups[key]
        wins = [r for r in g if r.get("result") == "victory"]
        fallen = [int(r.get("fallen", 0)) for r in g]
        fw = [int(r.get("fallen", 0)) for r in wins]
        flag = ""
        if len(wins) < len(g) / 2:
            flag = "teško"
        elif wins and statistics.mean(fw) < TOO_EASY_FALLEN:
            flag = "PRELAKO"
        row([f"{key[0]} / {key[1]}", str(len(g)), f"{len(wins)}/{len(g)}",
             fmt_mm(med([float(r["duration"]) for r in wins])),
             f"{min(fallen)}/{statistics.mean(fallen):.1f}/{max(fallen)}",
             f"{statistics.mean(fw):.1f}" if fw else "-",
             f"{statistics.mean(int(r.get('max_hero_level', 0)) for r in g):.1f}", flag])
    lines.append("")
    # Tempo: what the map introduces (castle levels, buildings, hero classes): allowed / affordable /
    # built-or-recruited, median seconds, and the share of the (median won) game left after it was built.
    lines.append("Tempo (median m:ss; dozvoljeno / može da se plati / izgrađeno; % = deo igre posle izgradnje):" if not markdown
                 else "Tempo (medijana m:ss: dozvoljeno / može da se plati / izgrađeno; % = deo igre posle izgradnje)\n")
    trow_head = ["map / style", "novo", "dozvoljeno", "plativo", "izgrađeno", "% igre posle"]
    if markdown:
        lines.append("| " + " | ".join(trow_head) + " |")
        lines.append("| " + " | ".join(["---"] * len(trow_head)) + " |")
    for key in keys:
        g = groups[key]
        dur = statistics.median([float(r["duration"]) for r in g]) if g else 0
        new = list(g[0].get("new_here", []))
        items: list[tuple[str, list[str], list[str], list[str]]] = []
        for lv in ("2", "3"):
            if any(lv in r.get("castle", {}) for r in g):
                items.append((f"castle Lv{lv}", ["castle", lv, "allowed"], ["castle", lv, "affordable"], ["castle", lv, "done"]))
        for x in new:
            if x.startswith("castle_lv"):
                continue
            if any(x in r.get("buildings", {}) for r in g) or x in ("guild_warrior", "tavern", "blacksmith", "marketplace", "guard_tower",
                                                                    "monastery", "guild_ranger", "wizard_tower", "guild_berserker", "guild_knight"):
                items.append((x, ["buildings", x, "allowed"], ["buildings", x, "affordable"], ["buildings", x, "ready"]))
            elif any(x in r.get("heroes", {}) for r in g):
                items.append((f"hero {x}", ["heroes", x, "allowed"], ["heroes", x, "affordable"], ["heroes", x, "first"]))
        for name, pa, pf, pd in items:
            a, f, d = med(tfield(g, pa)), med(tfield(g, pf)), med(tfield(g, pd))
            built = [x for x in tfield(g, pd) if x >= 0]
            # Per game: the share of that game still to play once it was built (median over the games).
            shares = [1.0 - t / max(1.0, float(r["duration"])) for r, t in zip(g, tfield(g, pd)) if t >= 0]
            share = f"{100.0 * statistics.median(shares):.0f}%" if shares else "nikad"
            share += f" ({len(built)}/{len(g)})" if len(built) < len(g) else ""
            name += " (novo)" if (name.startswith("castle Lv") and f"castle_lv{name[-1]}" in new) or name.split(" ")[-1] in new else ""
            cells = [f"{key[0]} / {key[1]}", name, fmt_mm(a), fmt_mm(f), fmt_mm(d), share]
            lines.append(("| " + " | ".join(cells) + " |") if markdown else
                         f"  {cells[0]:<28} {cells[1]:<16} {cells[2]:>8} {cells[3]:>8} {cells[4]:>8} {cells[5]:>10}")
    # Hero level when each wave is sent (GameRecord "by_wave"): median over the games that reached it.
    lines.append("")
    lines.append("Nivo heroja po talasu (medijana: prosečan nivo / najbolji, broj heroja; partije koje su stigle do talasa):")
    for key in keys:
        g = groups[key]
        per: dict[int, list[dict]] = {}
        for r in g:
            for e in r.get("by_wave", []):
                per.setdefault(int(e["wave"]), []).append(e)
        if not per:
            continue
        cells = []
        for w in sorted(per):
            es = per[w]
            t = statistics.median(float(e["t"]) for e in es)
            cells.append(f"T{w} {int(t) // 60}:{int(t) % 60:02d} {statistics.median(float(e['lvl_avg']) for e in es):.1f}/"
                         f"{statistics.median(int(e['lvl_max']) for e in es):.0f} ({statistics.median(int(e['heroes']) for e in es):.0f}h, {len(es)}p)")
        lines.append(f"  {key[0]} / {key[1]}: " + "  ".join(cells))
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--maps", default=",".join(CAMPAIGN[:4]))
    ap.add_argument("--styles", default="default,human")
    ap.add_argument("--games", type=int, default=3, help="games per map per style")
    ap.add_argument("--seed-base", type=int, default=100, help="play seeds are base, base+1, ...")
    ap.add_argument("--speed", type=int, default=1, help="game speed (with --fixed-fps 0 only; real-time deltas)")
    ap.add_argument("--time-limit", type=int, default=2400, help="game seconds before a timeout result")
    ap.add_argument("--timeout", type=int, default=900, help="real seconds before a game is killed")
    ap.add_argument("-j", type=int, default=1, help="parallel Godot processes (max 3)")
    ap.add_argument("--out", default="", help="results .jsonl (default: a new file in the temp folder)")
    ap.add_argument("--from", dest="src", default="", help="only summarize this results file")
    ap.add_argument("--markdown", action="store_true")
    ap.add_argument("--fixed-fps", type=int, default=60,
                    help="fixed frame step 1/N s of game time, as fast as the CPU runs: same seed = same game (0 = real-time)")
    ap.add_argument("--root", default="", help="run the games in this copy of the project (A/B tests)")
    a = ap.parse_args()
    FIXED_FPS[0] = a.fixed_fps
    if a.root:
        PROJECT[0] = Path(a.root)
    if a.src:
        recs = [json.loads(l) for l in Path(a.src).read_text(encoding="utf-8").splitlines() if l.strip()]
        print(summarize(recs, a.markdown))
        return 0
    out = Path(a.out) if a.out else Path(tempfile.gettempdir()) / f"gb_bot_batch_{int(time.time())}.jsonl"
    maps = [m for m in a.maps.split(",") if m]
    styles = [s for s in a.styles.split(",") if s]
    bad = [s for s in styles if s not in STYLES]
    if bad:
        print(f"unknown styles {bad} (known: {STYLES})")
        return 1
    jobs = [(m, s, a.seed_base + i) for m in maps for s in styles for i in range(a.games)]
    print(f"{len(jobs)} games -> {out}", flush=True)
    t0 = time.time()
    with ThreadPoolExecutor(max_workers=max(1, min(3, a.j))) as ex:
        for line in ex.map(lambda j: run_game(j[0], j[1], j[2], out, a.speed, a.time_limit, a.timeout), jobs):
            print(f"  [{time.time() - t0:5.0f} s] {line}", flush=True)
    recs = [json.loads(l) for l in out.read_text(encoding="utf-8").splitlines() if l.strip()] if out.exists() else []
    print()
    print(summarize(recs, a.markdown))
    print(f"\nresults: {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
