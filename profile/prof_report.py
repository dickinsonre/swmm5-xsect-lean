#!/usr/bin/env python3
"""Aggregate exact PC-sample counts (exact.tsv from gmon_exact.py) into per-function, per-file and per-stage shares.
Usage: python3 -I prof_report.py <profdir> <out.json> [id ...]
Each <profdir>/<id>/ holds exact.tsv and meta.txt."""
import sys, os, re, json
from collections import defaultdict

profdir, outjson = sys.argv[1], sys.argv[2]
ids = sys.argv[3:] or sorted(d for d in os.listdir(profdir) if os.path.isdir(os.path.join(profdir, d)))

STAGE = {
    "dynamic-wave solver": ["dynwave.c", "dwflow.c"],
    "cross-section geometry": ["xsect.c", "transect.c", "shape.c"],
    "link/node hydraulics": ["link.c", "node.c", "forcmain.c", "culvert.c", "roadway.c", "inlet.c", "street.c", "exfil.c"],
    "routing driver, KW, inflows, controls": ["routing.c", "flowrout.c", "kinwave.c", "inflow.c", "iface.c", "controls.c", "toposort.c", "hotstart.c"],
    "runoff and hydrology": ["runoff.c", "subcatch.c", "infil.c", "gwater.c", "snow.c", "lid.c", "lidproc.c", "rain.c", "gage.c", "climate.c", "rdii.c", "odesolve.c", "surfqual.c", "landuse.c"],
    "water quality": ["qualrout.c", "treatmnt.c"],
    "stats, mass balance, output": ["stats.c", "output.c", "report.c", "statsrpt.c", "massbal.c", "inputrpt.c"],
    "tables, dates, parsing": ["table.c", "datetime.c", "mathexpr.c", "hash.c", "input.c", "project.c", "keywords.c", "mempool.c", "findroot.c", "error.c", "swmm5.c", "main.c"],
}
FILE2STAGE = {f: s for s, fl in STAGE.items() for f in fl}
MATH = re.compile(r"pow|exp|log|sqrt|cbrt|sin|cos|tan|floor|ceil|fmod|rint|__ieee754|__math|fabs|hypot|__mul|__dubsin|__docos|branred|do_sin|do_cos")


def lib_class(name):
    return "libm (pow, exp, log, sqrt...)" if MATH.search(name) else "libc (file I/O, string, memory)"


def parse_exact(path):
    """exact.tsv from gmon_exact.py -> (rows[(count, func, file|None, line)], compiled{symbol: count})"""
    rows, comp = [], defaultdict(float)
    for ln in open(path, errors="replace"):
        if ln.startswith("#"):
            continue
        c, addr, cs, fn, f, line = ln.rstrip("\n").split("\t")
        c = float(c)
        rows.append((c, fn, f or None, int(line)))
        comp[cs] += c
    return rows, comp


res = {}
for i in ids:
    d = os.path.join(profdir, i)
    fl = os.path.join(d, "exact.tsv")
    if not os.path.exists(fl):
        continue
    meta = open(os.path.join(d, "meta.txt")).read().strip().split("|")
    rows, comp = parse_exact(fl)
    total = sum(r[0] for r in rows)
    if total <= 0:
        continue
    byfunc, byfile, bystage, byline = defaultdict(float), defaultdict(float), defaultdict(float), defaultdict(float)
    for s, fn, f, line in rows:
        if f is None:
            cls = lib_class(fn)
            key = f"{fn} [{'libm' if cls.startswith('libm') else 'libc'}]"
            byfile[cls] += s; bystage[cls] += s
        else:
            key = f"{fn} [{f}]"
            byfile[f] += s; bystage[FILE2STAGE.get(f, "other engine files")] += s
            byline[f"{f}:{line} ({fn})"] += s
        byfunc[key] += s
    srt = sorted(byfunc.items(), key=lambda kv: -kv[1])
    cum, n50, n80 = 0.0, None, None
    for k, (name, s) in enumerate(srt, 1):
        cum += s
        if n50 is None and cum >= 0.5 * total: n50 = k
        if n80 is None and cum >= 0.8 * total: n80 = k
    sym = [(c, n) for n, c in comp.items()]
    symtot = sum(c for c, _ in sym) or 1.0
    res[i] = dict(
        id=i, inp=meta[3], note=meta[4] if len(meta) > 4 else "", wall_s=float(meta[2]), cpu_sampled_s=round(total / 100, 2),
        samples=int(total),
        top_functions=[(n, round(100 * s / total, 1)) for n, s in srt[:15]],
        top1=round(100 * srt[0][1] / total, 1), top3=round(100 * sum(s for _, s in srt[:3]) / total, 1),
        top5=round(100 * sum(s for _, s in srt[:5]) / total, 1), n50=n50, n80=n80, n_funcs=len(srt),
        by_file=[(n, round(100 * s / total, 1)) for n, s in sorted(byfile.items(), key=lambda kv: -kv[1])[:10]],
        by_stage=[(n, round(100 * s / total, 1)) for n, s in sorted(bystage.items(), key=lambda kv: -kv[1])],
        hot_lines=[(n, round(100 * s / total, 1)) for n, s in sorted(byline.items(), key=lambda kv: -kv[1])[:8]],
        top_compiled_symbols=[(n, round(100 * s / symtot, 1)) for s, n in sorted(sym, key=lambda t: -t[0])[:8]],
    )
json.dump(res, open(outjson, "w"), indent=1)
for i, r in res.items():
    print(f"\n=== {i}  ({r['note']})  wall {r['wall_s']:.0f}s, {r['samples']} samples")
    print(f"    top1 {r['top1']}%  top3 {r['top3']}%  top5 {r['top5']}%   functions to reach 50%: {r['n50']}, 80%: {r['n80']} (of {r['n_funcs']})")
    print("    functions: " + "; ".join(f"{n} {p}%" for n, p in r["top_functions"][:8]))
    print("    stages:    " + "; ".join(f"{n} {p}%" for n, p in r["by_stage"][:6]))
    print("    compiled:  " + "; ".join(f"{n} {p}%" for n, p in r["top_compiled_symbols"][:4]))
