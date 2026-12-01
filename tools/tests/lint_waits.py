"""Test-suite lint "waits": every wait loop on game time in a test/probe/check must also end when
the match ends (`Game.over`), because game time stops after a victory / defeat and such a loop
would hang until the hard timeout (check_slots hung this way, 2026-12-01).
Scans scripts/dev/*.gd, tools/*.gd, tools/tests/*.gd, tools/guide/*.gd. Prints "WAITS OK" or the lines.
"""
import glob
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
bad = []
for pat in ("scripts/dev/*.gd", "tools/*.gd", "tools/tests/*.gd", "tools/guide/*.gd"):
    for f in glob.glob(str(ROOT / pat)):
        for i, line in enumerate(Path(f).read_text(encoding="utf-8").splitlines(), 1):
            if re.match(r"\s*while\b.*Game\.elapsed", line) and "Game.over" not in line:
                bad.append(f"{Path(f).relative_to(ROOT).as_posix()}:{i}: {line.strip()}")
if bad:
    print("\n".join(bad))
    print(f"WAITS FAIL: {len(bad)} wait loop(s) on Game.elapsed without 'not Game.over'")
    sys.exit(1)
print("WAITS OK")
