# The Quiet Failure question, asked of RDII alone (SI: LPS, mm, ha).
# A six-junction trunk sewer with dry weather flow at three junctions and
# three-triangle RTK inflow at the same three, DYNWAVE at 30 s, 10 days, four
# storms on a 5-minute gage. Variants:
#   base      - as built
#   half      - every R halved (the Quiet Failure bench's q2)
#   inflow    - no [RDII]; the base run's RDII flows given as [INFLOWS] time series
#   none      - no RDII at all
#   python3 cont_model.py <variant> <out.inp> [probe.txt from the base run, for 'inflow']
import sys
def hms(s): return f"{s//3600}:{(s%3600)//60:02d}:{s%60:02d}"
def make(variant, path, probe=None):
    nodes = [("J1", 30.0), ("J2", 29.0), ("J3", 28.0), ("J4", 27.0), ("J5", 26.0), ("J6", 25.0)]
    L = ["[TITLE]", f"RDII continuity, {variant}", "", "[OPTIONS]", "FLOW_UNITS LPS", "INFILTRATION HORTON",
         "FLOW_ROUTING DYNWAVE", "START_DATE 03/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 03/01/2026",
         "REPORT_START_TIME 00:00:00", "END_DATE 03/11/2026", "END_TIME 00:00:00", "REPORT_STEP 00:05:00",
         "WET_STEP 00:05:00", "DRY_STEP 00:05:00", "ROUTING_STEP 30", "VARIABLE_STEP 0", "", "[RAINGAGES]",
         "RG1  INTENSITY  0:05  1.0  TIMESERIES  RAIN", "", "[JUNCTIONS]"]
    L += [f"{n}  {e}  4  0  0  0" for n, e in nodes] + ["", "[OUTFALLS]", "OUT  24.0  FREE  NO", "", "[CONDUITS]"]
    ids = [n for n, _ in nodes] + ["OUT"]
    L += [f"C{i+1}  {ids[i]}  {ids[i+1]}  400  0.013  0  0  0  0" for i in range(6)]
    L += ["", "[XSECTIONS]"] + [f"C{i+1}  CIRCULAR  {[0.6,0.6,0.75,0.75,0.9,0.9][i]}  0  0  0  1" for i in range(6)]
    L += ["", "[DWF]"] + [f"{n}  FLOW  {q}  \"DPAT\"" for n, q in (("J1", 25), ("J3", 40), ("J5", 30))]
    L += ["", "[PATTERNS]", "DPAT  HOURLY  0.6 0.5 0.45 0.45 0.5 0.7 1.0 1.3 1.4 1.3 1.2 1.15",
          "DPAT  1.1 1.05 1.0 1.0 1.05 1.15 1.3 1.35 1.25 1.05 0.85 0.7", ""]
    f = 0.5 if variant == "half" else 1.0
    if variant in ("base", "half"):
        L += ["[HYDROGRAPHS]", "UH1  RG1",
              f"UH1  ALL  SHORT   {0.02*f:g}  1  2", f"UH1  ALL  MEDIUM  {0.03*f:g}  3  3",
              f"UH1  ALL  LONG    {0.04*f:g}  8  5", "",
              "[RDII]", "J1  UH1  120", "J3  UH1  200", "J5  UH1  160", ""]
    if variant == "inflow":
        series = {}
        for line in open(probe):
            w = line.split()
            if w[0] != "N": continue
            t = int(w[1])
            for k in range(2, len(w), 2):
                series.setdefault(w[k], []).append((t, float.fromhex(w[k+1]) * 28.316846592))  # cfs -> LPS
        L += ["[INFLOWS]"] + [f"{n}  FLOW  RD_{n}  FLOW  1.0  1.0" for n in series] + [""]
    L += ["[TIMESERIES]"]
    storms = [(12, 6, 8.0), (60, 3, 20.0), (130, 12, 5.0), (190, 2, 30.0)]    # start h, duration h, mm/hr
    for h0, d, i in storms:                       # one value per 5-minute gage interval
        L += [f"RAIN  {hms(h0*3600 + 300*k)}  {i}" for k in range(d * 12)] + [f"RAIN  {hms((h0+d)*3600)}  0"]
    if variant == "inflow":
        for n, pts in series.items():
            # held for each 300 s RDII step, as the routing reads the RDII file
            prev = None
            for t, q in pts:
                if prev is not None and prev[1] != q:
                    L.append(f"RD_{n}  {(t - 0.001)/3600:.7f}  {prev[1]:.9g}")
                L.append(f"RD_{n}  {t/3600:.7f}  {q:.9g}")
                prev = (t, q)
            L.append(f"RD_{n}  {(prev[0] + 300)/3600:.7f}  0")
    L += ["", "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
