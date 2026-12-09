# Finding 14: hand-calculated HDS-5 submerged inlet-control headwater against
# the engine, for the three mitered codes and a non-mitered control.
#   python3 handcheck.py <dir with stock/fixed engines and culvert_model.py run outputs>
# HDS-5 Appendix A (US units, Ku = 1): HW/D = c (Q / (A D^0.5))^2 + Y - 0.5 S,
# with +0.7 S in place of -0.5 S for mitered inlets.
import sys, math, subprocess, os
B = sys.argv[1]; here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here); import culvert_model
FT, M3 = 0.3048, 0.0283168466
D = 0.9; A = math.pi / 4 * D * D; Q = 1.5; S = 0.02
codes = {1: ("circular concrete, square edge w/headwall (control)", 0.0398, 0.67, False),
         5: ("circular CMP, mitered to slope", 0.0463, 0.75, True),
         37: ("pipe arch CMP 18\" corner radius, mitered", 0.0463, 0.75, True),
         46: ("arch CMP, mitered", 0.0473, 0.75, True)}
x = (Q / M3) / ((A / FT**2) * math.sqrt(D / FT))     # Q / (A D^0.5), US units
print(f"Q = {Q} m3/s on a {D} m circular barrel, slope {S}: Q/(A D^0.5) = {x:.3f} (submerged above 4.0)")
for code, (name, c, Y, mit) in codes.items():
    slope_term = 0.7 * S if mit else -0.5 * S
    hw_hds5 = D * (c * x * x + Y + slope_term)
    hw_swmm = D * (c * x * x + Y + (7.0 * S if mit else -0.5 * S))
    culvert_model.make(f"{B}/cv.inp", code, S)
    res = {}
    for e in ("stock", "fixed"):
        out = subprocess.run([f"{B}/{e}", f"{B}/cv.inp", f"{B}/c.rpt", f"{B}/c.out"], capture_output=True, text=True).stdout
        rows = [tuple(map(float, l.split())) for l in out.splitlines()]
        res[e] = next(r[1] - 10 for r in rows if r[3] >= Q)
    print(f"code {code:2d} {name}: hand HDS-5 {hw_hds5:.3f} m, hand with SWMM's term {hw_swmm:.3f} m; "
          f"engine stock {res['stock']:.3f} m, engine with -0.7S {res['fixed']:.3f} m")
