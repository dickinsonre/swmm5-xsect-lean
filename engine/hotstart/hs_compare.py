# Compares a restarted run (second half, from a hotstart file) with the
# continuous run over the same hours: largest difference in every node,
# link and subcatchment variable, over all objects, and where it happened.
#   python3 hs_compare.py full.out restart.out offset_periods
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "common"))
from swmmout import Out
F, R, off = Out(sys.argv[1]), Out(sys.argv[2]), int(sys.argv[3])
assert abs(F.date(off) - R.date(0)) < 1e-6, (F.date(off), R.date(0))
VARS = {"subcatch": ["rain", "snow", "evap", "infil", "runoff", "gw flow", "gw elev", "soil moist", "TSS"],
        "node": ["depth", "head", "volume", "lat inflow", "inflow", "flooding", "TSS"],
        "link": ["flow", "depth", "velocity", "volume", "capacity", "TSS"]}
for kind in ("subcatch", "node", "link"):
    for v, vn in enumerate(VARS[kind][:R.nv[kind]]):
        worst = (0, None, None, 0, 0); peak = 0
        for name in R.names[kind]:
            for k in range(R.nper):
                a = F.value(off + k, kind, name, v); b = R.value(k, kind, name, v)
                peak = max(peak, abs(a))
                if abs(a - b) > worst[0]: worst = (abs(a - b), name, k, a, b)
        d, name, k, a, b = worst
        first = "identical" if d == 0 else f"max |diff| {d:.4g} at {name}, period {k + 1} (continuous {a:.5g}, restart {b:.5g}); largest value {peak:.4g}"
        print(f"{kind:8s} {vn:11s} {first}")
