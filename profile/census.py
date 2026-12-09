#!/usr/bin/env python3
"""Census of SWMM5 .inp files: routing method, object counts, features, a rough work estimate.
Usage: python3 -I census.py <corpus_root> <out.csv>
Reads .inp files as data only (text parse); runs nothing."""
import os, sys, csv, re
from datetime import datetime

root, out = sys.argv[1], sys.argv[2]
COUNT = ["JUNCTIONS", "OUTFALLS", "STORAGE", "DIVIDERS", "CONDUITS", "PUMPS", "ORIFICES", "WEIRS",
         "OUTLETS", "SUBCATCHMENTS", "LID_USAGE", "POLLUTANTS", "GROUNDWATER", "RDII", "TRANSECTS",
         "CONTROLS", "SNOWPACKS", "INLET_USAGE", "TREATMENT", "DWF", "INFLOWS", "FILES"]


def tsec(s):
    p = s.split(":")
    try:
        p = [float(x) for x in p]
    except ValueError:
        return None
    if len(p) == 1:
        return p[0]  # seconds (routing step may be decimal seconds)
    while len(p) < 3:
        p.append(0.0)
    return p[0] * 3600 + p[1] * 60 + p[2]


def parse(path):
    sec = None
    counts = dict.fromkeys(COUNT, 0)
    opt = {}
    xs = {}
    try:
        with open(path, "r", errors="replace") as f:
            for line in f:
                s = line.strip()
                if not s or s.startswith(";"):
                    continue
                if s.startswith("["):
                    sec = s.strip("[]").upper()
                    continue
                if sec == "OPTIONS":
                    t = s.split()
                    if len(t) >= 2:
                        opt[t[0].upper()] = t[1]
                elif sec == "XSECTIONS":
                    t = s.split()
                    if len(t) >= 2:
                        xs[t[1].upper()] = xs.get(t[1].upper(), 0) + 1
                elif sec == "CONTROLS":
                    if s.upper().startswith("RULE"):
                        counts["CONTROLS"] += 1
                elif sec == "TRANSECTS":
                    if s.upper().startswith("X1"):
                        counts["TRANSECTS"] += 1
                elif sec in counts:
                    counts[sec] += 1
    except OSError:
        return None
    dur = None
    try:
        sd = opt.get("START_DATE"); ed = opt.get("END_DATE")
        st = opt.get("START_TIME", "00:00:00"); et = opt.get("END_TIME", "00:00:00")
        if sd and ed:
            def dt(d, t):
                tt = (t.split(":") + ["0", "0"])[:3]
                d = d.replace("-", "/")
                return datetime.strptime(d, "%m/%d/%Y").timestamp() + int(float(tt[0])) * 3600 + int(float(tt[1])) * 60 + float(tt[2])
            dur = dt(ed, et) - dt(sd, st)
    except Exception:
        dur = None
    rstep = tsec(opt.get("ROUTING_STEP", "")) if opt.get("ROUTING_STEP") else None
    wstep = tsec(opt.get("WET_STEP", "")) if opt.get("WET_STEP") else None
    repstep = tsec(opt.get("REPORT_STEP", "")) if opt.get("REPORT_STEP") else None
    links = sum(counts[k] for k in ("CONDUITS", "PUMPS", "ORIFICES", "WEIRS", "OUTLETS"))
    nodes = sum(counts[k] for k in ("JUNCTIONS", "OUTFALLS", "STORAGE", "DIVIDERS"))
    route_work = (links * dur / rstep) if (dur and rstep and rstep > 0) else None
    runoff_work = (counts["SUBCATCHMENTS"] * dur / wstep) if (dur and wstep and wstep > 0) else None
    topx = ";".join(f"{k}:{v}" for k, v in sorted(xs.items(), key=lambda kv: -kv[1])[:4])
    return dict(path=os.path.relpath(path, root), bytes=os.path.getsize(path),
                routing=opt.get("FLOW_ROUTING", "").upper(), units=opt.get("FLOW_UNITS", "").upper(),
                infil=opt.get("INFILTRATION", "").upper(), nodes=nodes, links=links,
                dur_days=round(dur / 86400, 3) if dur else "", routing_step=rstep, wet_step=wstep,
                report_step=repstep, threads=opt.get("THREADS", ""),
                surcharge=opt.get("SURCHARGE_METHOD", "").upper(),
                route_work=round(route_work) if route_work else "",
                runoff_work=round(runoff_work) if runoff_work else "", xsects=topx, **counts)


rows = []
for d, dn, fn in os.walk(root):
    if ".git" in d.split(os.sep):
        continue
    for f in fn:
        if f.lower().endswith(".inp"):
            r = parse(os.path.join(d, f))
            if r:
                rows.append(r)
with open(out, "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader(); w.writerows(rows)
print("inp files:", len(rows))
from collections import Counter
print("routing:", Counter(r["routing"] for r in rows).most_common(8))
for k in ("SUBCATCHMENTS", "LID_USAGE", "POLLUTANTS", "GROUNDWATER", "RDII", "TRANSECTS", "PUMPS", "CONTROLS", "SNOWPACKS", "INLET_USAGE", "FILES"):
    print(f"  with {k}: {sum(1 for r in rows if r[k] > 0)}")
