# LID test deck (SI: CMS, mm, m, ha). Eight 1 ha subcatchments, 60% impervious,
# one LID type each (500 m2, treating all the impervious runoff), 10 days with
# three storms and 4 mm/day evaporation.
#   python3 lid_model.py <out.inp> [wet_step_s]
import sys
def hms(s): return f"{s//3600:02d}:{(s%3600)//60:02d}:{s%60:02d}"
LIDS = {
 "BC": ["BC", "SURFACE 150 0.0 0.1 1.0 5", "SOIL 600 0.5 0.2 0.1 50 10 90",
        "STORAGE 300 0.75 5 0", "DRAIN 3 0.5 150 6"],
 "RG": ["RG", "SURFACE 150 0.0 0.1 1.0 5", "SOIL 450 0.45 0.2 0.1 25 10 110",
        "STORAGE 0 0.75 3 0"],
 "GR": ["GR", "SURFACE 50 0.0 0.1 1.0 5", "SOIL 100 0.5 0.2 0.1 50 10 90",
        "DRAINMAT 25 0.5 0.1"],
 "IT": ["IT", "SURFACE 150 0.0 0.1 1.0 5", "STORAGE 1000 0.4 10 0", "DRAIN 2 0.5 100 6"],
 "PP": ["PP", "SURFACE 5 0.0 0.015 1.0 5", "PAVEMENT 150 0.15 0 250 0",
        "STORAGE 300 0.75 5 0", "DRAIN 3 0.5 50 6"],
 "RB": ["RB", "STORAGE 1200 0.75 0 0", "DRAIN 1 0.5 0 6"],
 "RD": ["RD", "SURFACE 50 0.0 0.1 1.0 5", "DRAIN 1 0.5 0 0"],
 "VS": ["VS", "SURFACE 200 0.0 0.2 1.0 5"],
}
def make(path, wet=300, only=None):
    names = [k for k in LIDS if only is None or k in only]
    L = ["[TITLE]", "LID test", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION HORTON", "FLOW_ROUTING KINWAVE",
         "START_DATE 06/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 06/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 06/11/2026", "END_TIME 00:00:00", "REPORT_STEP 00:15:00", f"WET_STEP {hms(wet)}",
         "DRY_STEP 01:00:00", "ROUTING_STEP 30", "", "[EVAPORATION]", "CONSTANT 4.0", "",
         "[RAINGAGES]", "RG1  INTENSITY  0:05  1.0  TIMESERIES  RAIN", "", "[SUBCATCHMENTS]"]
    L += [f"S_{n}  RG1  OUT  1.0  60  100  1.0  0" for n in names] + ["", "[SUBAREAS]"]
    L += [f"S_{n}  0.015  0.20  1.5  5.0  25  OUTLET" for n in names] + ["", "[INFILTRATION]"]
    L += [f"S_{n}  60  8  3.0  7  0" for n in names] + ["", "[LID_CONTROLS]"]
    for n in names:
        L += [f"L_{n}  {LIDS[n][0]}"] + [f"L_{n}  {ln}" for ln in LIDS[n][1:]]
    L += ["", "[LID_USAGE]"] + [f"S_{n}  L_{n}  1  500  20  0  100  0" for n in names]
    L += ["", "[OUTFALLS]", "OUT  0  FREE  NO", "", "[TIMESERIES]"]
    storms = [(10, 3, 15.0), (100, 1, 45.0), (170, 8, 6.0)]
    for h0, d, i in storms:
        L += [f"RAIN  {hms(h0*3600 + 300*k)}  {i}" for k in range(d * 12)] + [f"RAIN  {hms((h0+d)*3600)}  0"]
    L += ["", "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 300)
