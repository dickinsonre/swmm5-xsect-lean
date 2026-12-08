# Two pumps drawing from one wet well (SI units). Writes the same model twice,
# with the [PUMPS] lines in each order.   python3 pumps.py
def make(path, first, threads=1, c1=("PUMP4  0  0.08", "3  0.08"), c2=("PUMP4  0  0.05", "3  0.05"), y0=0,
         onoff=("0  0", "0  0"), npumps=2):
    pumps = {"P1": f"P1  WW  O1  C1  ON  {onoff[0]}", "P2": f"P2  WW  O2  C2  ON  {onoff[1]}"}
    order = (["P1", "P2"] if first == "P1" else ["P2", "P1"])[:npumps]
    L = ["[TITLE]", "two pumps, one wet well", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026",
         "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 04:00:00", "REPORT_STEP 00:05:00",
         "WET_STEP 00:05:00", "DRY_STEP 01:00:00", "ROUTING_STEP 5", "ALLOW_PONDING NO", f"THREADS {threads}", "",
         "[JUNCTIONS]", "J0  12.0  3  0  0  0", f"WW  10.0  3  {y0}  0  0", "",
         "[OUTFALLS]", "O1  5.0  FREE  NO", "O2  5.0  FREE  NO", "",
         "[CONDUITS]", "C0  J0  WW  80  0.013  0  0  0  0", "",
         "[PUMPS]"] + [pumps[p] for p in order] + ["",
         "[XSECTIONS]", "C0  CIRCULAR  0.6  0  0  0  1", "",
         "[CURVES]", f"C1  {c1[0]}", f"C1  {c1[1]}", f"C2  {c2[0]}", f"C2  {c2[1]}", "",
         "[INFLOWS]", "J0  FLOW  TSIN  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "TSIN  0:00  0.02", "TSIN  1:00  0.10", "TSIN  2:00  0.10", "TSIN  2:30  0.03", "TSIN  4:00  0.01", "",
         "[REPORT]", "INPUT NO", "CONTROLS NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
HEAD = dict(c1=("PUMP3  6  0.08", "10  0.02"), c2=("PUMP3  6  0.05", "10  0.01"))
ONOFF = ("1.0  0.2", "1.2  0.3")
if __name__ == "__main__":
    # overdraw: the same wet well with one pump and with two
    make("pumps_flat_one.inp", "P1", npumps=1)
    make("pumps_flat_two.inp", "P1")
    make("pumps_head_one.inp", "P1", npumps=1, **HEAD)
    make("pumps_head_two.inp", "P1", **HEAD)
    make("pumps_head_two_onoff.inp", "P1", onoff=ONOFF, **HEAD)
    make("pumps_flat_two_onoff.inp", "P1", onoff=ONOFF)
    # order: the [PUMPS] lines swapped, wet well starting 1 m deep
    kw = dict(c1=("PUMP4  0  0.06", "3  0.06"), c2=("PUMP4  0  0.05", "3  0.05"), y0=1)
    make("pumps_P1first.inp", "P1", **kw)
    make("pumps_P2first.inp", "P2", **kw)
    make("pumps_P1first_threads.inp", "P1", threads=8, **kw)
