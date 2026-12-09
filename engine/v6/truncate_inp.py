#!/usr/bin/env python3
"""Copy a SWMM5 .inp with only END_DATE / END_TIME (and optionally REPORT_STEP) changed in [OPTIONS].
Usage: python3 -I truncate_inp.py <src.inp> <dst.inp> <MM/DD/YYYY> <HH:MM:SS> [REPORT_STEP]
Refuses if the model references external files (so a copy cannot silently lose its inputs)."""
import sys, re
src, dst, d, t = sys.argv[1:5]
rep = sys.argv[5] if len(sys.argv) > 5 else None   # optional new REPORT_STEP (HH:MM:SS)
out, sec, changed = [], None, {}
for line in open(src, "r", errors="replace"):
    s = line.strip()
    if s.startswith("["):
        sec = s.strip("[]").upper()
    toks = s.split()
    if sec == "OPTIONS" and toks and not s.startswith(";"):
        k = toks[0].upper()
        if k == "END_DATE":
            changed["END_DATE"] = toks[1]; line = f"END_DATE             {d}\n"
        elif k == "END_TIME":
            changed["END_TIME"] = toks[1]; line = f"END_TIME             {t}\n"
        elif k == "REPORT_STEP" and rep:
            print(f"  REPORT_STEP {toks[1]} -> {rep}"); line = f"REPORT_STEP          {rep}\n"
    if sec in ("FILES",) and toks and not s.startswith(";") and not s.startswith("[") and toks[0].upper() != "SAVE":
        sys.exit(f"REFUSED: [FILES] entry present: {s[:80]}")
    if sec in ("TIMESERIES", "RAINGAGES", "TEMPERATURE", "EVAPORATION") and re.search(r"\bFILE\b", s, re.I) and not s.startswith(";"):
        sys.exit(f"REFUSED: external file reference in [{sec}]: {s[:80]}")
    out.append(line)
if set(changed) != {"END_DATE", "END_TIME"}:
    sys.exit(f"REFUSED: END_DATE/END_TIME not both found ({changed})")
open(dst, "w").writelines(out)
print(f"{src.split('/')[-1]}: END {changed['END_DATE']} {changed['END_TIME']} -> {d} {t}")
