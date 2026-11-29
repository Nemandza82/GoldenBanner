"""Run image jobs from art/v6/make_prompts.py in parallel: python art/v6/gen.py <key|prefix*> ... [--force] [-j 4]
Each job writes art/v6/<key>.png from art/v6/prompts/<key>.txt with its refs and aspect."""
import argparse, fnmatch, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, 'art/v6')
from make_prompts import JOBS, write_all
ap = argparse.ArgumentParser(); ap.add_argument('keys', nargs='+'); ap.add_argument('--force', action='store_true'); ap.add_argument('-j', type=int, default=4)
a = ap.parse_args()
write_all()
keys = [k for p in a.keys for k in JOBS if fnmatch.fnmatch(k, p)]
def run(k):
    out = f'art/v6/{k}.png'
    if os.path.exists(out) and not a.force: return f'skip {k}'
    aspect, refs = JOBS[k]['aspect'], JOBS[k]['refs']
    env = dict(os.environ, ASPECT=aspect)
    for t in range(2):
        r = subprocess.run(['node', 'tools/art/nb.mjs', f'art/v6/prompts/{k}.txt', out, *refs], env=env, capture_output=True, text=True)
        if r.returncode == 0: return r.stdout.strip()
    return f'FAIL {k}: {r.stderr.strip()[:200]}'
with ThreadPoolExecutor(a.j) as ex:
    for m in ex.map(run, keys): print(m, flush=True)
