#!/usr/bin/env python3
"""Parse C geometry tables (xsect.dat or xsect_tables.hpp) -> exact rationals; report structure.
Usage: python3 -I tables_probe.py <file> <out.json>"""
import re, json, sys
from fractions import Fraction as F
src = open(sys.argv[1]).read()
src = re.sub(r'//[^\n]*', '', src); src = re.sub(r'/\*.*?\*/', '', src, flags=re.S)
tabs = {}
for m in re.finditer(r'double\s+(\w+)\s*\[(\d+)\]\s*=\s*\{([^}]*)\}', src):
    vals = [v.strip() for v in m.group(3).split(',') if v.strip()]
    assert len(vals) == int(m.group(2)), m.group(1)
    tabs[m.group(1)] = vals
json.dump(tabs, open(sys.argv[2], 'w'), indent=0)
def lowend(t):
    out = []
    for i in (0, 1):
        d = t[i+1] - t[i]; c = t[i]/2 - t[i+1] + t[i+2]/2
        out.append((d - c, d + c))
    return out
print(f"{'table':20s} {'n':>3s} strictInc  lowEndOK  t0>=0  peak@")
for k, v in tabs.items():
    if k[:2] not in ('A_', 'Y_', 'S_', 'R_', 'W_'): continue
    t = [F(x) for x in v]
    inc = all(t[i] < t[i+1] for i in range(len(t)-1))
    le = lowend(t); ok = all(a >= 0 and b >= 0 for a, b in le)
    mx = max(t); im = t.index(mx)
    print(f"{k:20s} {len(t):3d} {str(inc):9s}  {str(ok):8s}  {str(t[0] >= 0):5s}  {im}/{len(t)-1}" + ("" if ok else f"   slopes seg0={tuple(float(x) for x in le[0])} seg1={tuple(float(x) for x in le[1])}"))
