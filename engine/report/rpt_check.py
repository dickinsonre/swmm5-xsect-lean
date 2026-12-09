# Report writer check: every number in the .rpt's time series tables against
# the same quantity in the binary .out, and the summary tables' reported
# maxima and totals against what the .out holds.
#   python3 rpt_check.py <rpt> <out>
import sys, os, re
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "common"))
from swmmout import Out
rpt = open(sys.argv[1], errors="replace").read().splitlines(); O = Out(sys.argv[2])
# column -> (kind, out variable index); TSS is the first pollutant
COLS = {"subcatch": {"Precip.": 0, "Losses": None, "Runoff": 4, "GW Elev.": 6, "GW Flow": 5, "TSS": 8},
        "node": {"Inflow": 4, "Flooding": 5, "Depth": 0, "Head": 1, "TSS": 6},
        "link": {"Flow": 0, "Velocity": 2, "Depth": 1, "Capacity/": 4, "Capacity": 4, "TSS": 5}}
KIND = {"Subcatchment": "subcatch", "Node": "node", "Link": "link"}
worst = {}; count = 0; over = []
i = 0
while i < len(rpt):
    m = re.match(r"\s*<<< (Subcatchment|Node|Link) (\S+) >>>", rpt[i])
    if not m: i += 1; continue
    kind, name = KIND[m.group(1)], m.group(2)
    head = rpt[i + 2]
    cols = [c for c in re.split(r"\s{2,}", head.strip()) if c not in ("Date", "Time")]
    cols = ["Capacity" if c.startswith("Capacity") else c for c in cols]
    i += 5; k = 0
    while i < len(rpt) and re.match(r"\s+\d\d/\d\d/\d{4}", rpt[i]):
        vals = rpt[i].split()[2:]
        for c, v in zip(cols, vals):
            var = COLS[kind].get(c)
            if var is None: continue
            x = O.value(k, kind, name, var)
            if c == "Precip." : pass
            d = abs(float(v) - x)
            dec = len(v.split(".")[1]) if "." in v else 0
            tol = 0.5 * 10 ** (-dec) + 1e-9
            count += 1
            key = (kind, c)
            if d > worst.get(key, (0,))[0]: worst[key] = (d, name, k + 1, v, x)
            if d > tol: over.append((kind, name, c, k + 1, v, x))
        i += 1; k += 1
print(f"time series cells compared: {count}; cells off by more than half the last printed digit: {len(over)}")
for (kind, c), (d, name, k, v, x) in sorted(worst.items()):
    print(f"  {kind:8s} {c:9s} largest difference {d:.3g} ({name}, period {k}: report {v}, .out {x:.6g})")
for o in over[:10]: print("  over:", o)
# summary tables
def table(title, ncol):
    j = next(j for j, l in enumerate(rpt) if l.strip() == title)
    rows = {}; j += 1
    while not rpt[j].startswith("  ---"): j += 1
    j += 1
    while not rpt[j].startswith("  ---"): j += 1
    j += 1
    while rpt[j].strip():
        p = rpt[j].split(); rows[p[0]] = p; j += 1
    return rows
nd = table("Node Depth Summary", 0)
print("Node Depth Summary 'Reported Max Depth' against the largest depth in the .out:")
for n, p in nd.items():
    mx = max(O.series("node", n, 0))
    print(f"  {n:6s} report {p[-1]}  .out {mx:.3f}  max over routing steps {p[3]}")
lf = table("Link Flow Summary", 0)
print("Link Flow Summary 'Maximum |Flow|' against the largest |flow| in the .out (report steps only):")
for n, p in lf.items():
    mx = max(abs(v) for v in O.series("link", n, 0))
    print(f"  {n:6s} report {p[2]}  .out {mx:.3f}")
of = table("Outfall Loading Summary", 0)
print("Outfall Loading Summary total volume against the .out flow integrated over report periods:")
for n, p in of.items():
    if n not in O.names["node"]: continue
    q = O.series("node", n, 4); vol = sum(q) * O.step / 1e6
    print(f"  {n:6s} report {p[4]} 10^6 L  .out (rectangles) {vol*1000:.3f} 10^6 L")
