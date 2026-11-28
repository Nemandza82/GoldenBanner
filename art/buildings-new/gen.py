"""Runs tools/art/nb.mjs for the given sprite keys (parallel). Usage: python gen.py <suffix> key..."""
import json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
D = 'art/buildings-new'
jobs = json.load(open(f'{D}/prompts/jobs.json'))
suf = sys.argv[1]
keys = sys.argv[2:] or list(jobs)


def run(k):
    pr = f'{D}/prompts/{k}.txt'
    out = f'{D}/src/{k}-{suf}.png'
    r = subprocess.run(['node', 'tools/art/nb.mjs', pr, out] + jobs[k], capture_output=True, text=True)
    return k, (r.stdout + r.stderr).strip()[-200:]


with ThreadPoolExecutor(5) as ex:
    for k, msg in ex.map(run, keys):
        print(k, msg, flush=True)
