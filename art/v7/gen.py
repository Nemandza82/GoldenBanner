"""Run art/v7/jobs.py jobs in parallel: python art/v7/gen.py <key|glob> ... [--tag b] [-j 4]
Writes art/v7/<key>[-<tag>].png (a tag keeps earlier tries)."""
import argparse, fnmatch, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, 'art/v7')
from jobs import JOBS, write_all
ap = argparse.ArgumentParser(); ap.add_argument('keys', nargs='+'); ap.add_argument('--tag', default='')
ap.add_argument('--force', action='store_true'); ap.add_argument('-j', type=int, default=4)
a = ap.parse_args()
write_all()
keys = [k for p in a.keys for k in JOBS if fnmatch.fnmatch(k, p)]
def run(k):
    out = f'art/v7/{k}{"-" + a.tag if a.tag else ""}.png'
    if os.path.exists(out) and not a.force: return f'skip {out}'
    for r in JOBS[k]['refs']:
        if not os.path.exists(r): return f'FAIL {k}: missing ref {r}'
    env = dict(os.environ, ASPECT=JOBS[k]['aspect'])
    for t in range(2):
        r = subprocess.run(['node', 'tools/art/nb.mjs', f'art/v7/prompts/{k}.txt', out, *JOBS[k]['refs']], env=env, capture_output=True, text=True)
        if r.returncode == 0: return r.stdout.strip()
    return f'FAIL {k}: {r.stderr.strip()[:200]}'
with ThreadPoolExecutor(a.j) as ex:
    for m in ex.map(run, keys): print(m, flush=True)
