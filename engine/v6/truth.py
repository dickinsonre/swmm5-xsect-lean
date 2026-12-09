#!/usr/bin/env python3
"""Error of each compiled lookup against the exact real-number value of the shared polynomial.
Usage: python3 -I truth.py <dump.txt> <tables.json>   (tables.json: decimal literals as strings)"""
import sys, json
from fractions import Fraction as F
tabs = json.load(open(sys.argv[2]))
def truth(t, x):
    # t: list of doubles as exact Fractions (the C tables are doubles, not the decimal literals)
    n = len(t); N = n - 1
    if x >= 1: return t[N]
    s = x * N; i = s.numerator // s.denominator; f = s - i
    y = t[i] + f * (t[i+1] - t[i])
    if i < 2: y = y + f * (f - 1) * (t[i] / 2 - t[i+1] + t[i+2] / 2)
    return max(y, F(0))
stats = {}
for ln in open(sys.argv[1]):
    name, xs, e, f, l = ln.split()
    t = [F(float(v)) for v in tabs[name]]          # exact value of each double table entry
    x = F(float.fromhex(xs)); tv = truth(t, x)
    for k, v in (("exact", e), ("fast", f), ("local", l)):
        err = abs(F(float.fromhex(v)) - tv)
        st = stats.setdefault((name, k), [F(0), F(0), 0])
        st[0] = max(st[0], err); st[1] += err; st[2] += 1
U = F(1, 2**53)
print(f"{'table':16s} | max error (units of 2^-53 = 1.1e-16)      | mean error")
print(f"{'':16s} | {'exact':>8s} {'fast':>8s} {'local':>8s}          | {'exact':>8s} {'fast':>8s} {'local':>8s}")
tot = {"exact": [F(0), F(0), 0], "fast": [F(0), F(0), 0], "local": [F(0), F(0), 0]}
for name in dict.fromkeys(n for n, _ in stats):
    r = [stats[(name, k)] for k in ("exact", "fast", "local")]
    print(f"{name:16s} | " + " ".join(f"{float(a[0]/U):8.2f}" for a in r) + "          | " + " ".join(f"{float(a[1]/a[2]/U):8.3f}" for a in r))
    for k, a in zip(("exact", "fast", "local"), r):
        tot[k][0] = max(tot[k][0], a[0]); tot[k][1] += a[1]; tot[k][2] += a[2]
print("ALL".ljust(16) + " | " + " ".join(f"{float(tot[k][0]/U):8.2f}" for k in tot) + "          | " + " ".join(f"{float(tot[k][1]/tot[k][2]/U):8.3f}" for k in tot))
print("max abs error:", {k: f"{float(tot[k][0]):.2e}" for k in tot})
