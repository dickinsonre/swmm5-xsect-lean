#!/usr/bin/env python3
"""Disk-light pass: run each model on several engines, keep only the .rpt
continuity numbers, delete .rpt/.out as it goes. Resumable.
  python3 variant_pass.py <root> <list> <tsv> <engine> [<engine> ...]
Output columns: model, then for each engine: rc, route, runoff, flood."""
import os, sys, subprocess, tempfile, shutil
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "corpus"))
from compare_lib import rpt

root, lst, tsv, engines = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
done = set()
if os.path.exists(tsv):
    done = {l.split("\t")[0] for l in open(tsv) if l.strip()}
models = [m for m in open(lst).read().splitlines() if m and m not in done]

def one(m):
    p = os.path.join(root, m)
    d = tempfile.mkdtemp(prefix="vp_", dir="/tmp")
    row = [m]
    for e in engines:
        r, o = os.path.join(d, "r.rpt"), os.path.join(d, "r.out")
        try:
            rc = subprocess.run(["timeout", "120", e, os.path.basename(p), r, o],
                                cwd=os.path.dirname(p), stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL,
                                env=dict(os.environ, OMP_NUM_THREADS="1")).returncode
        except Exception:
            rc = -1
        v = rpt(r) if os.path.exists(r) else {"route": "", "runoff": "", "flood": ""}
        row += [str(rc), v["route"], v["runoff"], v["flood"]]
        for f in (r, o):
            if os.path.exists(f): os.remove(f)
    shutil.rmtree(d, ignore_errors=True)
    return "\t".join(row)

with ThreadPoolExecutor(2) as ex, open(tsv, "a") as f:
    for line in ex.map(one, models):
        f.write(line + "\n"); f.flush()
