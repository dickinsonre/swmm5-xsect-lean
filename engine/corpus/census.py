# Which of the models that ran contain each feature a fix touches, read from
# the .inp text: so a fix that changed nothing can be told apart from a fix
# with nothing to act on.   python3 census.py <work_dir> <corpus_root>
import sys, os, re, collections
W, ROOT = sys.argv[1], sys.argv[2]
ids = dict(l.rstrip("\n").split("|", 1) for l in open(os.path.join(W, "ids.txt")))
def sections(t):
    out = collections.defaultdict(list); cur = None
    for line in t.splitlines():
        s = line.split(";")[0].strip()
        if not s: continue
        if s.startswith("["): cur = s.upper(); continue
        out[cur].append(s.split())
    return out
F = collections.Counter()
for i, path in ids.items():
    if open(os.path.join(W, "r", i, "stock.rc")).read().strip() != "0": continue
    S = sections(open(os.path.join(ROOT, path), errors="replace").read())
    opts = {r[0].upper(): " ".join(r[1:]).upper() for r in S["[OPTIONS]"] if r}
    route = opts.get("FLOW_ROUTING", "DYNWAVE")
    wells = collections.Counter(r[1] for r in S["[PUMPS]"] if len(r) > 2)
    curves = collections.defaultdict(list); ctype = {}
    for r in S["[CURVES]"]:
        if len(r) >= 4: ctype[r[0]] = r[1].upper(); curves[r[0]].append((float(r[2]), float(r[3])))
        elif len(r) == 3: curves[r[0]].append((float(r[1]), float(r[2])))
    rising3 = [c for c, t in ctype.items() if t == "PUMP3" and any(b[1] > a[1] for a, b in zip(curves[c], curves[c][1:]))]
    has = {
      "f05_slot": opts.get("SURCHARGE_METHOD") == "SLOT",
      "f06_pumps": any(v > 1 for v in wells.values()) or bool(S["[PUMPS]"]),
      "f06_pumps (2+ on one wet well)": any(v > 1 for v in wells.values()),
      "f08_evap": bool(S["[SUBCATCHMENTS]"]),
      "f09_greenampt": "GREEN" in opts.get("INFILTRATION", "") or any("GREEN" in " ".join(r).upper() for r in S["[INFILTRATION]"]) or bool(S["[STORAGE]"]),
      "f12_roof": any(len(r) > 1 and r[1].upper() == "RD" for r in S["[LID_CONTROLS]"]),
      "f14_culvert": any(len(r) > 7 and r[7].isdigit() and r[7] != "0" for r in S["[XSECTIONS]"]),
      "f14_culvert (mitered code 5, 37 or 46)": any(len(r) > 7 and r[7] in ("5", "37", "46") for r in S["[XSECTIONS]"]),
      "f16_grate / f31_saginlet": bool(S["[INLETS]"]),
      "f17_pid": any("PID" in " ".join(r).upper() for r in S["[CONTROLS]"]),
      "f18_weir": any(len(r) > 3 and r[3].upper() in ("V-NOTCH", "SIDEFLOW") for r in S["[WEIRS]"]),
      "f19_orifice": any(len(r) > 3 and r[3].upper() == "BOTTOM" for r in S["[ORIFICES]"]),
      "f23_rdiimonth": bool(S["[RDII]"]),
      "f28_kwcap": route == "KINWAVE",
      "f32_pump3dqdh (Type 3 curve)": any(t == "PUMP3" for t in ctype.values()),
      "f32_pump3dqdh (Type 3 curve rising with head)": bool(rising3),
      "f29_snowplow": any(len(r) > 7 and r[1].upper() == "REMOVAL" for r in S["[SNOWPACKS]"]),
    }
    for k, v in has.items(): F[k] += bool(v)
    F["models"] += 1
for k in sorted(F): print(f"{k}\t{F[k]}")
