#!/usr/bin/env python3
"""Noise floor: how far stock's own routing continuity moves when ROUTING_STEP
is changed by 1% (no code change). Prints model, % steps not converging,
stock route error, perturbed route error.
  python3 noise_floor.py <root> <list> <stock engine>"""
import os, re, sys, subprocess, tempfile, shutil
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "corpus"))
from compare_lib import rpt
root, lst, eng = sys.argv[1:4]
def hms(v):
    if ":" in v:
        p = [float(x) for x in v.split(":")]; p = [0]*(3-len(p)) + p
        return p[0]*3600 + p[1]*60 + p[2]
    return float(v)
for m in open(lst).read().split("\n"):
    if not m: continue
    p = os.path.join(root, m); d = os.path.dirname(p)
    t = open(p, errors="replace").read()
    mm = re.search(r"^(\s*ROUTING_STEP\s+)(\S+)", t, re.M)
    step = hms(mm.group(2)) if mm else 20.0
    t2 = (t[:mm.start(2)] + "%.4f" % (step * 0.99) + t[mm.end(2):]) if mm else t
    res = []
    for text in (t, t2):
        f = tempfile.NamedTemporaryFile("w", suffix=".inp", dir=d, delete=False)
        f.write(text); f.close()
        r = f.name[:-4] + ".rpt"; o = f.name[:-4] + ".out"
        subprocess.run(["timeout", "120", eng, f.name, r, o], cwd=d,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        v = rpt(r)["route"] if os.path.exists(r) else ""
        nc = ""
        if os.path.exists(r):
            q = re.search(r"% of Steps Not Converging\s*:\s*([\d.]+)", open(r, errors="replace").read())
            nc = q.group(1) if q else ""
        res.append((v, nc))
        for x in (f.name, r, o):
            if os.path.exists(x): os.remove(x)
    print(f"{m}\t{res[0][1]}\t{res[0][0]}\t{res[1][0]}", flush=True)
