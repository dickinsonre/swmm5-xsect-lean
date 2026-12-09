#!/usr/bin/env python3
"""Copy a .inp, scaling EVERY conduit's Manning n by (1 + eps). Sensitivity control only.
Usage: python3 -I perturb_all.py <src.inp> <dst.inp> <eps>"""
import sys
src, dst, eps = sys.argv[1], sys.argv[2], float(sys.argv[3])
out, sec, k = [], None, 0
for line in open(src, "r", errors="replace"):
    s = line.strip()
    if s.startswith("["): sec = s.strip("[]").upper()
    elif sec == "CONDUITS" and s and not s.startswith(";"):
        t = line.split(); n0 = float(t[4]); n1 = n0 * (1 + eps)
        if n1 != n0:
            # replace the 5th whitespace-separated token only
            parts = line.split(None, 5); parts[4] = repr(n1)
            line = "\t".join(parts[:5]) + "\t" + (parts[5] if len(parts) > 5 else "\n"); k += 1
    out.append(line)
open(dst, "w").writelines(out); print(f"{k} conduits scaled by 1+{eps:g}")
