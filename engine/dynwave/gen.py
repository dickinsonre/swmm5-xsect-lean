# Writes a looped junction/conduit grid as a SWMM5 .inp (US units, as EPA SWMM's
# internal units are ft and cfs). Options: shuffle node lines, shuffle link lines, THREADS.
import random, sys
def make(path, threads=1, shuf_nodes=None, shuf_links=None, varstep=0, nx=5, ny=4, big=1.0, losses=False, slot=False):
    J = [(i, j) for j in range(ny) for i in range(nx)]
    nm = lambda i, j: f"J{j}{i}"
    elev = lambda i, j: 100.0 - 0.37 * i - 0.53 * j
    junc = [f"{nm(i,j)}  {elev(i,j):.3f}  6  0  0  0" for i, j in J]
    cond, xs = [], []
    for i, j in J:
        if i + 1 < nx:
            c = f"H{j}{i}"; cond.append(f"{c}  {nm(i,j)}  {nm(i+1,j)}  {310+7*i+3*j}  0.013  0  0  0  0")
            xs.append(f"{c}  CIRCULAR  {big*(1.25+0.25*((i+j)%3))}  0  0  0  1")
        if j + 1 < ny:
            c = f"V{j}{i}"; cond.append(f"{c}  {nm(i,j)}  {nm(i,j+1)}  {280+5*i+11*j}  0.015  0  0  0  0")
            xs.append(f"{c}  RECT_CLOSED  {big*(1.0+0.25*((i+2*j)%3))}  {big*1.5}  0  0  1")
    cond.append(f"OUT  {nm(nx-1,ny-1)}  O1  200  0.013  0  0  0  0"); xs.append(f"OUT  CIRCULAR  {big*2.5}  0  0  0  1")
    infl = [f"{nm(i,j)}  FLOW  TS{(i+j)%3}  FLOW  1.0  {0.6+0.1*i+0.07*j:.2f}" for i, j in J if (i + 2*j) % 3 == 0]
    # loss coefficients are tied to conduit names before any shuffling
    loss = [f"{c.split()[0]}  {0.5 if k % 3 == 0 else 0}  {0.3 if k % 2 == 0 else 0}  {0.1 * (k % 4):.1f}"
            for k, c in enumerate(cond) if k % 5 != 4]
    if shuf_nodes is not None: random.Random(shuf_nodes).shuffle(junc)
    if shuf_links is not None:
        r = random.Random(shuf_links); r.shuffle(cond)
    L = ["[TITLE]", "order-independence test grid", "", "[OPTIONS]", "FLOW_UNITS CFS", "INFILTRATION HORTON",
         "FLOW_ROUTING DYNWAVE", "LINK_OFFSETS DEPTH", "START_DATE 01/01/2026", "START_TIME 00:00:00",
         "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 03:00:00",
         "REPORT_STEP 00:05:00", "WET_STEP 00:05:00", "DRY_STEP 01:00:00", "ROUTING_STEP 5",
         f"VARIABLE_STEP {varstep}", "INERTIAL_DAMPING PARTIAL", "NORMAL_FLOW_LIMITED BOTH", "ALLOW_PONDING NO",
         "SKIP_STEADY_STATE NO", "MIN_SLOPE 0", f"THREADS {threads}", f"SURCHARGE_METHOD {'SLOT' if slot else 'EXTRAN'}", "",
         "[JUNCTIONS]"] + junc + ["", "[OUTFALLS]", f"O1  {elev(nx-1,ny-1)-1.0:.3f}  FREE  NO", "",
         "[CONDUITS]"] + cond + ["", "[XSECTIONS]"] + xs + ["", "[INFLOWS]"] + infl + ["", "[TIMESERIES]",
         "TS0 0:00 0.2", "TS0 0:30 4.0", "TS0 1:00 9.0", "TS0 1:30 2.0", "TS0 3:00 0.3",
         "TS1 0:00 0.1", "TS1 0:20 6.0", "TS1 0:50 11.0", "TS1 1:40 1.0", "TS1 3:00 0.2",
         "TS2 0:00 0.3", "TS2 0:45 7.5", "TS2 1:15 3.0", "TS2 2:00 8.0", "TS2 3:00 0.1", "",
         ] + (["[LOSSES]"] + loss + [""] if losses else []) + [
         "[REPORT]", "INPUT NO", "CONTROLS NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    # surcharging grid, free-surface grid (pipes 2.4 times larger), unbranched chain
    for tag, kw in (("grid", {}), ("free", {"big": 2.4}), ("chain", {"nx": 14, "ny": 1})):
        make(f"{tag}_base.inp", 1, **kw)
        make(f"{tag}_threads.inp", 8, **kw)
        make(f"{tag}_nodes.inp", 1, shuf_nodes=11, **kw)
        make(f"{tag}_links.inp", 1, shuf_links=7, **kw)
    make("grid_base_varstep.inp", 1, varstep=0.75)
    make("loss_base.inp", 1, losses=True)
    for v, kw in (("base", {}), ("threads", {"threads": 8}), ("nodes", {"shuf_nodes": 11}), ("links", {"shuf_links": 7})):
        make(f"slot_{v}.inp", slot=True, **{"threads": 1, **kw})
    make("loss_links.inp", 1, shuf_links=7, losses=True)
    make("grid_links_varstep.inp", 1, shuf_links=7, varstep=0.75)
