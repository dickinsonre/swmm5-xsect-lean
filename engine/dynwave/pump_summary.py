# Continuity errors and [PUMPS]-order differences for the pump models.   python3 pump_summary.py <dir>
import sys, re, os
B = sys.argv[1]
def ce(n):
    t = open(os.path.join(B, n + ".rpt"), encoding="latin-1").read()
    m = re.findall(r"Flow Routing Continuity.*?Continuity Error \(%\) \.+\s+(-?[\d.]+)", t, re.S)
    e = re.findall(r"External (Inflow|Outflow) \.+\s+([\d.]+)", t)
    return (m[0] if m else "ERROR"), {k: v for k, v in e}
print("flow routing continuity error, external inflow vs outflow (hectare-m):")
for n in ("pumps_flat_one", "pumps_flat_two", "pumps_flat_two_onoff", "pumps_head_one", "pumps_head_two", "pumps_head_two_onoff"):
    c, e = ce(n); print(f"  {n:24s} {c:>8s} %   in {e.get('Inflow')}  out {e.get('Outflow')}")
def load(n):
    d = {}
    for l in open(os.path.join(B, n + ".txt")):
        r = l.split()
        if r[0] == "L": d.setdefault(r[1], []).append(float.fromhex(r[2]))
    return d
A, C, T = load("pumps_P1first"), load("pumps_P2first"), load("pumps_P1first_threads")
for p in ("P1", "P2"):
    n = sum(1 for x, y in zip(A[p], C[p]) if x != y)
    mx = max(abs(x - y) for x, y in zip(A[p], C[p]))
    rel = max(abs(x - y) / max(abs(x), abs(y)) for x, y in zip(A[p], C[p]) if x != y) if n else 0
    print(f"[PUMPS] order swapped, {p}: {n} of {len(A[p])} steps differ, largest {mx:.2e} m3/s ({rel:.1e} relative)")
print("1 vs 8 threads:", "bit-identical" if A == T else "differ")
