# Dynamic wave benchmark against hand hydraulics (SI). A 2 km rectangular
# channel, 3 m wide, n 0.015, slope 0.001, in twenty 100 m conduits, steady
# inflow; the run lasts 12 h so the end state is steady.
#   Case NORMAL: NORMAL outfall; every depth should equal Manning's normal depth.
#   Case FIXED:  outfall stage fixed above normal depth; the depths should follow
#                the M1 backwater curve, computed here by the standard step
#                method on the same 100 m spacing (and by a 1 m reference).
#   python3 dw_bench.py <engine> <workdir> [Q]
import sys, os, math, subprocess
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "common"))
from swmmout import Out
eng, B = sys.argv[1], sys.argv[2]; Q = float(sys.argv[3]) if len(sys.argv) > 3 else 3.0
W, n, S0, N, L = 3.0, 0.015, 0.001, 20, 100.0
def sf(y): A = W * y; R = A / (W + 2 * y); return (n * Q / (A * R ** (2 / 3))) ** 2
def ynormal():
    lo, hi = 1e-4, 20
    for _ in range(200):
        m = (lo + hi) / 2
        lo, hi = (m, hi) if sf(m) > S0 else (lo, m)
    return (lo + hi) / 2
def E(y): return y + (Q / (W * y)) ** 2 / 19.62
def backwater(ydown, dx):
    # standard step upstream from the outfall; returns depth at every 100 m station
    y = ydown; out = [y]; steps = int(round(L / dx))
    for i in range(N):
        for _ in range(steps):
            lo, hi = max(y - 1.0, 0.5), y + 1e-9     # upstream depth: E(yu) - E(y) = dx * (Sf avg - S0)
            f = lambda yu: E(yu) - E(y) - dx * (0.5 * (sf(yu) + sf(y)) - S0)
            for _ in range(200):
                m = (lo + hi) / 2
                lo, hi = (lo, m) if f(m) > 0 else (m, hi)
            y = (lo + hi) / 2
        out.append(y)
    return out[::-1]          # station 0 (upstream) .. station N (outfall)
def deck(path, outfall, stage):
    inv = [10 + S0 * L * (N - i) for i in range(N + 1)]
    Lns = ["[TITLE]", "dw benchmark", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE", "START_DATE 01/01/2026",
           "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026",
           "END_TIME 12:00:00", "REPORT_STEP 00:15:00", "ROUTING_STEP 2", "VARIABLE_STEP 0", "NORMAL_FLOW_LIMITED SLOPE",
           "INERTIAL_DAMPING NONE", "", "[JUNCTIONS]"]
    Lns += [f"J{i}  {inv[i]:.4f}  6  0  0  0" for i in range(N)]
    Lns += ["", "[OUTFALLS]", f"OUT  {inv[N]:.4f}  " + (f"FIXED  {inv[N] + stage:.6f}  NO" if outfall == "FIXED" else "NORMAL  NO"), "", "[CONDUITS]"]
    names = [f"J{i}" for i in range(N)] + ["OUT"]
    Lns += [f"C{i}  {names[i]}  {names[i+1]}  {L}  {n}  0  0  0  0" for i in range(N)]
    Lns += ["", "[XSECTIONS]"] + [f"C{i}  RECT_OPEN  6  {W}  0  0  1" for i in range(N)]
    Lns += ["", "[INFLOWS]", f"J0  FLOW  \"\"  FLOW  1.0  1.0  {Q}", "", "[REPORT]", "INPUT NO", "NODES ALL", "LINKS ALL", ""]
    open(path, "w").write("\n".join(Lns))
def run(outfall, stage=0):
    p = os.path.join(B, f"bench_{outfall}.inp"); deck(p, outfall, stage)
    subprocess.run([eng, p, p[:-4] + ".rpt", p[:-4] + ".out"], stdout=subprocess.DEVNULL, check=True)
    o = Out(p[:-4] + ".out"); last = o.nper - 1
    ys = [o.value(last, "node", f"J{i}", 0) for i in range(N)] + [o.value(last, "node", "OUT", 0)]
    qs = [o.value(last, "link", f"C{i}", 0) for i in range(N)]
    return ys, qs
yn = ynormal()
ys, qs = run("NORMAL")
print(f"Q {Q} m3/s, normal depth by Manning {yn:.4f} m, critical {(Q*Q/9.81/W/W)**(1/3):.4f} m")
print(f"NORMAL outfall: SWMM depths {min(ys[:-1]):.4f} to {max(ys[:-1]):.4f} m (largest error {max(abs(y-yn) for y in ys[:-1])*1000:.1f} mm); "
      f"flows {min(qs):.4f} to {max(qs):.4f} m3/s")
for stage in (1.5 * yn, 2.5 * yn):
    ys, qs = run("FIXED", stage)
    h100 = backwater(stage, 100.0); h1 = backwater(stage, 1.0)
    e100 = max(abs(a - b) for a, b in zip(ys, h100)); e1 = max(abs(a - b) for a, b in zip(ys, h1))
    print(f"FIXED outfall depth {stage:.4f} m: SWMM upstream depth {ys[0]:.4f} m; standard step (100 m) {h100[0]:.4f}, (1 m) {h1[0]:.4f}; "
          f"largest difference along the channel {e100*1000:.1f} mm against 100 m steps, {e1*1000:.1f} mm against 1 m steps")
    print("   station:      " + " ".join(f"{i*100:6d}" for i in range(0, N + 1, 4)))
    print("   SWMM:         " + " ".join(f"{ys[i]:6.3f}" for i in range(0, N + 1, 4)))
    print("   step, 1 m:    " + " ".join(f"{h1[i]:6.3f}" for i in range(0, N + 1, 4)))
