"""Golden Banner test suite: ONE runner for every check, with a PASS/FAIL table.

Run before every commit:
    python -X utf8 tools/tests/run_tests.py            # fast set (~3-4 min)
    python -X utf8 tools/tests/run_tests.py --full     # + spacing check (~4 min), bot smoke games, slow probes
    python -X utf8 tools/tests/run_tests.py gear cancel  # only these tests (names or name prefixes)
    python -X utf8 tools/tests/run_tests.py --list     # the tests, their set and timeout

A test is a list of steps (a Godot run or a Python script). A step PASSES when its output has every
`expect` text, at least `passes` lines ending in "-> PASS" and no line ending in "-> FAIL".
Any "SCRIPT ERROR" / "Parse Error" / "Failed to load script" line kills the step at once (a scene that
fails to compile would otherwise wait forever), and every step has a hard timeout (the whole process
tree is killed). Logs: <temp>/goldenbanner_tests/<test>.log (path printed on failure).

Tests never touch the player's data: direct (command-line) starts run read-only (DevCli.parse ->
Campaign.disable_saving, Autosave off), suspend files go to a temp folder (--suspend-file /
--ui-profile-dir), and the play log is off for them (PlayLog).

Probes (scripts/dev/probes.gd) are named: `--probe=<name>` (see DevProbes.NAMED). Adding a test:
append a T(...) below; a probe test prints its own "PROBE ... -> PASS/FAIL" line.
Exit code: 0 when every selected test passed, 1 otherwise.
"""
from __future__ import annotations

import argparse
import glob
import os
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LOG_DIR = Path(tempfile.gettempdir()) / "goldenbanner_tests"
FAIL_RE = re.compile(r"-> FAIL\s*$|(CHECK|NUMBERS|PARSE|WAITS) FAIL")
KILL_ON = ("SCRIPT ERROR", "Parse Error", "Failed to load script", "Can't load the script")


def godot_exe() -> str:
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    pat = os.path.expandvars(r"%LOCALAPPDATA%/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/godot_console.exe")
    hits = glob.glob(pat)
    if not hits:
        sys.exit("Godot not found: set GODOT=<path to godot_console.exe>")
    return hits[0]


@dataclass
class Step:
    """One process. `game` = user args after "--" for the main scene; `scene` = a test scene."""
    game: list[str] | None = None
    scene: str | None = None
    python: list[str] | None = None
    expect: list[str] = field(default_factory=list)
    passes: int = 0
    timeout: float = 120.0


@dataclass
class Test:
    name: str
    steps: list[Step]
    full_only: bool = False
    what: str = ""


def T(name: str, what: str, *steps: Step, full: bool = False) -> Test:
    return Test(name, list(steps), full, what)


def probe(map_id: str, args: str, passes: int = 1, timeout: float = 120.0, expect: list[str] | None = None) -> Step:
    return Step(game=[f"--map={map_id}"] + args.split(), passes=passes, timeout=timeout, expect=expect or [])


# {tmp} = a fresh temp folder per test run.
TESTS: list[Test] = [
    T("parse", "every .gd under scripts/ and tools/ compiles",
      Step(scene="res://tools/tests/parse_all.tscn", expect=["PARSE OK"], timeout=90)),
    T("waits", "every wait loop on game time in tests/probes also ends on Game.over (tools/tests/lint_waits.py)",
      Step(python=["tools/tests/lint_waits.py"], expect=["WAITS OK"], timeout=30)),
    T("maps", "map texts vs MapFacts, selectors on several seeds (tools/check_maps.gd)",
      Step(scene="res://tools/check_maps.tscn", expect=["MAP CHECK OK"], timeout=400)),
    T("slots", "suspend slots: random A/B + campaign nodes (tools/check_slots.gd)",
      Step(scene="res://tools/check_slots.tscn", game=["--ui-profile-dir={tmp}/profile"], expect=["SLOTS CHECK OK"], timeout=300)),
    T("playlog", "a game from the menus writes one play log record (test folder), with the tempo fields",
      Step(scene="res://tools/tests/check_playlog.tscn", game=["--ui-profile-dir={tmp}/profile"], expect=["PLAYLOG CHECK OK"], timeout=180)),
    T("guide_numbers", "guide's Python formulas == the game's (tools/guide/check_numbers.py)",
      Step(python=["tools/guide/check_numbers.py"], expect=["GUIDE NUMBERS OK"], timeout=320)),
    T("names", "hero names unused first, each with its face",
      probe("green_valley", "--probe=names")),
    T("orphans", "heroes of a fallen guild move into the rebuilt one; Cancel Upgrade button disappears",
      probe("green_valley", "--probe=orphans", passes=2)),
    T("door", "a hurt hero at a guarded castle door does not flicker in and out",
      probe("green_valley", "--probe=door --speed=4")),
    T("features", "exclusive buildings; workers speed up construction",
      probe("green_valley", "--probe=features", passes=2)),
    T("worker_flee", "a bitten worker reaches the castle alive (6 trials)",
      probe("green_valley", "--probe=worker_flee --speed=4", timeout=200)),
    T("react", "a hero turns on the biter at once (cadence interrupts)",
      probe("green_valley", "--probe=react")),
    T("monastery", "the first Monastery recruit picks the order, the other path closes",
      probe("green_valley", "--probe=monastery")),
    T("area", "build zone edges N/S/E/W, zone grows around buildings, tower range and sight",
      probe("green_valley", "--probe=area", passes=2)),
    T("cancel", "cancel construction (refund, spot + nav free) and cancel upgrade",
      probe("green_valley", "--probe=cancel", passes=2)),
    T("cancel_save", "a site under construction survives Save & Quit and can be cancelled after resume",
      probe("green_valley", "--probe=cancel_save --suspend-file={tmp}/cancel.save", passes=0, expect=["SUSPENDED"]),
      Step(game=["--resume-file={tmp}/cancel.save", "--probe=cancel_check"], passes=1)),
    T("gear", "class gear: the priestess heals first then shops, the monk's gear is free",
      probe("green_valley", "--probe=gear --speed=4", timeout=150)),
    T("hp_cap", "every hero class: armor T1..T6 + 6 level-ups, hp <= max_hp and hp_text never shows current > max",
      probe("green_valley", "--probe=hp_cap")),
    T("result", "the result card names the map's strongest hero (fallen too)",
      probe("green_valley", "--probe=result")),
    T("fixes", "wave_from(all) skips sleeping lairs, dropped groups, rally, unreachable flags, town threat",
      probe("howling_hills", "--probe=fixes --speed=4", passes=3, timeout=200)),
    T("fixes_wolfvale", "the same fixes on Wolfvale (gate guards stay at their camp)",
      probe("wolfvale", "--probe=fixes --speed=4", passes=3, timeout=240)),
    T("audit", "BUG-AUDIT #5 caravan bounty, #25 orphans; hero buffs/timers survive Save & Quit",
      probe("troll_bridge", "--probe=audit --suspend-file={tmp}/audit.save", passes=2, expect=["SUSPENDED"]),
      Step(game=["--resume-file={tmp}/audit.save", "--probe=audit_check"], passes=1)),
    T("burst_save", "a lair burst cut by Save & Quit comes out in full after the resume",
      probe("green_valley", "--probe=burst --suspend-file={tmp}/burst.save", passes=0, expect=["SUSPENDED"]),
      Step(game=["--resume-file={tmp}/burst.save", "--probe=burst_check"], passes=1)),
    T("elder_save", "Thornwood: Save & Quit with the Elder Spirit alive -> resume -> kill -> victory",
      probe("spider_woods", "--probe=elder_save --suspend-file={tmp}/elder.save --speed=4", passes=0, expect=["SUSPENDED"], timeout=200),
      Step(game=["--resume-file={tmp}/elder.save", "--probe=elder_check"], passes=1)),
    T("boss_save", "Wolfvale: a wounded boss keeps HP and phase over Save & Quit, no second boss",
      probe("wolfvale", "--probe=boss_save --suspend-file={tmp}/boss.save --speed=8", passes=0, expect=["SUSPENDED"], timeout=240),
      Step(game=["--resume-file={tmp}/boss.save", "--probe=boss_check", "--speed=4"], passes=1, timeout=150)),
    T("caravan_lose", "Troll Bridge: the map goes on after the first lost caravan",
      probe("troll_bridge", "--probe=caravan_lose")),
    # --- full set -------------------------------------------------------------------------------
    T("caravan", "Troll Bridge: escorted caravans arrive on both routes (ambush on the way)",
      probe("troll_bridge", "--probe=caravan --speed=8", timeout=400), full=True),
    T("caravan_save", "a caravan suspended mid-route continues and arrives after the resume",
      probe("troll_bridge", "--probe=caravan_save --suspend-file={tmp}/caravan.save --speed=8", passes=0, expect=["SUSPENDED"], timeout=300),
      Step(game=["--resume-file={tmp}/caravan.save", "--probe=caravan_check", "--speed=8"], passes=1, timeout=400), full=True),
    T("lair_state", "Howling Hills: heroes on a sleeping lair always hit it (never stand idle at it)",
      probe("howling_hills", "--probe=lair_state:dire_den --speed=4", timeout=200), full=True),
    T("xl", "random XL: bosses in their lairs, each kill counts per instance",
      Step(game=["--skirmish", "--size=XL", "--seed=7", "--probe=xl"], passes=1, timeout=400), full=True),
    T("spacing", "drawn building bases never overlap side by side (tools/check_spacing.gd, ~4 min)",
      Step(scene="res://tools/check_spacing.tscn", expect=["SPACING CHECK OK"], timeout=600), full=True),
    T("bot_green_valley", "bot smoke game: Green Valley to the end, no script errors",
      Step(game=["--map=green_valley", "--autoplay", "--speed=8", "--seed=1", "--time-limit=1800"],
           expect=["RESULT:"], timeout=600), full=True),
    T("bot_howling_hills", "bot smoke game: Howling Hills to the end, no script errors",
      Step(game=["--map=howling_hills", "--autoplay", "--speed=8", "--seed=1", "--time-limit=1800"],
           expect=["RESULT:"], timeout=600), full=True),
]


def _kill_tree(p: subprocess.Popen) -> None:
    if p.poll() is not None:
        return
    if os.name == "nt":
        # godot_console.exe starts godot.exe as a child: kill the whole tree.
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
    else:
        p.kill()


def run_step(step: Step, tmp: Path, log) -> tuple[bool, str, list[str]]:
    sub = lambda s: s.replace("{tmp}", tmp.as_posix())
    if step.python is not None:
        cmd = [sys.executable, "-X", "utf8"] + [sub(a) for a in step.python]
    else:
        cmd = [godot_exe(), "--headless", "--path", str(ROOT)]
        if step.scene:
            cmd.append(step.scene)
        user = [sub(a) for a in (step.game or [])]
        if user:
            cmd += ["--"] + user
    log.write("$ " + " ".join(cmd) + "\n")
    p = subprocess.Popen(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                         encoding="utf-8", errors="replace")
    q: queue.Queue = queue.Queue()

    def pump() -> None:
        for line in p.stdout:  # type: ignore[union-attr]
            q.put(line)
        q.put(None)

    threading.Thread(target=pump, daemon=True).start()
    lines: list[str] = []
    t0 = time.time()
    killed = ""
    while True:
        try:
            line = q.get(timeout=0.5)
        except queue.Empty:
            if time.time() - t0 > step.timeout:
                killed = f"timeout after {int(step.timeout)} s"
                _kill_tree(p)
                break
            continue
        if line is None:
            break
        line = line.rstrip("\n")
        lines.append(line)
        log.write(line + "\n")
        if any(k in line for k in KILL_ON):
            killed = line.strip()
            # A few more lines carry the file and line number of the error.
            end = time.time() + 1.0
            while time.time() < end:
                try:
                    more = q.get(timeout=0.2)
                except queue.Empty:
                    continue
                if more is None:
                    break
                lines.append(more.rstrip("\n"))
                log.write(more)
            _kill_tree(p)
            break
    try:
        p.wait(timeout=10)
    except subprocess.TimeoutExpired:
        _kill_tree(p)
    if killed:
        where = next((l.strip() for l in lines if l.strip().startswith("at:") and "res://" in l), "")
        return False, killed + (f" ({where})" if where else ""), lines
    fails = [l for l in lines if FAIL_RE.search(l)]
    if fails:
        return False, fails[0].strip()[:220], lines
    missing = [e for e in step.expect if not any(e in l for l in lines)]
    if missing:
        return False, f"missing '{missing[0]}'", lines
    passes = sum(1 for l in lines if l.rstrip().endswith("-> PASS"))
    if passes < step.passes:
        return False, f"{passes}/{step.passes} PASS lines", lines
    if step.python is not None and p.returncode not in (0, None):
        return False, f"exit code {p.returncode}", lines
    return True, f"{passes} PASS" if step.passes else "ok", lines


def _why_more(lines: list[str]) -> str:
    """A lost / won match in the middle of a test explains most odd failures."""
    end = next((l for l in lines if "RESULT: defeat" in l or "RESULT: victory" in l), "")
    return f" [the match ended: {end[end.find('RESULT:'):][:40]}]" if end else ""


def run_test(t: Test) -> tuple[bool, str, float, Path]:
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    log_path = LOG_DIR / f"{t.name}.log"
    tmp = Path(tempfile.mkdtemp(prefix=f"gb_{t.name}_"))
    (tmp / "profile").mkdir()
    t0 = time.time()
    ok, reason = True, ""
    with open(log_path, "w", encoding="utf-8") as log:
        for i, s in enumerate(t.steps):
            ok, reason, out = run_step(s, tmp, log)
            if not ok:
                reason += _why_more(out) if s.game is not None and "--autoplay" not in s.game else ""
                if len(t.steps) > 1:
                    reason = f"step {i + 1}: {reason}"
                break
    shutil.rmtree(tmp, ignore_errors=True)
    return ok, reason, time.time() - t0, log_path


def main() -> int:
    ap = argparse.ArgumentParser(description="Golden Banner test suite")
    ap.add_argument("names", nargs="*", help="tests to run (names or prefixes); default: the fast set")
    ap.add_argument("--full", action="store_true", help="also the slow tests (spacing, bot smoke games, slow probes)")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    if a.list:
        for t in TESTS:
            steps = sum(1 for _ in t.steps)
            print(f"{t.name:18} {'full' if t.full_only else 'fast':4}  {int(sum(s.timeout for s in t.steps)):4d} s  {steps} step(s)  {t.what}")
        return 0
    if a.names:
        chosen = [t for t in TESTS if any(t.name == n or t.name.startswith(n) for n in a.names)]
        unknown = [n for n in a.names if not any(t.name == n or t.name.startswith(n) for t in TESTS)]
        if unknown:
            print("unknown tests: " + ", ".join(unknown) + " (see --list)")
            return 1
    else:
        chosen = [t for t in TESTS if a.full or not t.full_only]
    results = []
    t_all = time.time()
    for t in chosen:
        print(f"... {t.name}", flush=True)
        ok, reason, secs, log_path = run_test(t)
        results.append((t, ok, reason, secs, log_path))
        print(f"    {'PASS' if ok else 'FAIL'}  {secs:5.0f} s  {reason}" + ("" if ok else f"\n    log: {log_path}"), flush=True)
    print()
    print(f"{'TEST':18} {'RESULT':6} {'TIME':>6}  REASON")
    for t, ok, reason, secs, _ in results:
        print(f"{t.name:18} {'PASS' if ok else 'FAIL':6} {secs:5.0f}s  {reason}")
    failed = [r for r in results if not r[1]]
    print(f"\n{'TESTS OK' if not failed else 'TESTS FAIL'}: {len(results) - len(failed)}/{len(results)} passed in {time.time() - t_all:.0f} s")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
