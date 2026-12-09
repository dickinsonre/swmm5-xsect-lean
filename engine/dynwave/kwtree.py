# A branching tree network (SI units) for kinematic wave and steady flow
# routing, written with its [CONDUITS] lines in two different orders.
#   python3 kwtree.py
import random
def make(path, routing, shuffle=None):
    # main trunk T0..T6 to outfall; three branches join at T2, T4, T5; one pair of branches joins at B1
    conds = []
    def c(name, a, b, L): conds.append(f"{name}  {a}  {b}  {L}  0.013  0  0  0  0")
    for k in range(6): c(f"CT{k}", f"T{k}", f"T{k+1}", 90 + 7 * k)
    c("CT6", "T6", "OUT", 60)
    for br, join in (("A", 2), ("B", 4), ("C", 5)):
        for k in range(3): c(f"C{br}{k}", f"{br}{k}", f"{br}{k+1}" if k < 2 else f"T{join}", 70 + 5 * k)
    c("CD0", "D0", "B1", 80)      # second branch into B1
    nodes = [f"T{k}" for k in range(7)] + [f"{b}{k}" for b in "ABC" for k in range(3)] + ["D0"]
    elev = {n: 30 - 0.4 * i for i, n in enumerate(nodes)}
    elev.update({f"T{k}": 20 - 0.5 * k for k in range(7)})
    for b, j in (("A", 2), ("B", 4), ("C", 5)):
        for k in range(3): elev[f"{b}{k}"] = elev[f"T{j}"] + 1.5 - 0.4 * k
    elev["D0"] = elev["B1"] + 0.8
    if shuffle is not None: random.Random(shuffle).shuffle(conds)
    names = [l.split()[0] for l in conds]
    L = ["[TITLE]", "kinematic wave tree", "", "[OPTIONS]", "FLOW_UNITS CMS", f"FLOW_ROUTING {routing}",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 03:00:00", "REPORT_STEP 00:05:00", "WET_STEP 00:05:00", "DRY_STEP 01:00:00",
         "ROUTING_STEP 30", "", "[JUNCTIONS]"] + [f"{n}  {elev[n]:.3f}  3  0  0  0" for n in nodes] + ["",
         "[OUTFALLS]", f"OUT  {elev['T6'] - 0.6:.3f}  FREE  NO", "", "[CONDUITS]"] + conds + ["", "[XSECTIONS]"] + \
        [f"{n}  CIRCULAR  {0.6 if n.startswith('CT') else 0.45}  0  0  0  1" for n in names] + ["", "[INFLOWS]"] + \
        [f"{n}  FLOW  TS{i % 3}  FLOW  1.0  {0.02 + 0.01 * (i % 4):.2f}" for i, n in enumerate(nodes)] + ["",
         "[TIMESERIES]", "TS0 0:00 0", "TS0 0:40 1.0", "TS0 1:30 0.2", "TS0 3:00 0",
         "TS1 0:00 0", "TS1 0:20 0.6", "TS1 1:10 1.2", "TS1 3:00 0", "TS2 0:00 0", "TS2 1:00 0.8", "TS2 3:00 0", "",
         "[REPORT]", "INPUT NO", "CONTROLS NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    for r, tag in (("KINWAVE", "kw"), ("STEADY", "sf")):
        make(f"tree_{tag}_base.inp", r)
        make(f"tree_{tag}_links.inp", r, shuffle=3)
        make(f"tree_{tag}_links2.inp", r, shuffle=17)
