# Groundwater test decks (SI: CMS, mm, m, ha). One 20 ha pervious subcatchment
# over an aquifer draining to junction J1; 20 days with two storms.
#   python3 gw_model.py <out.inp> deep_loss_mm_per_hr [a1 b1] [aquifer_depth_m] [initial_water_table_m]
import sys
def make(path, lc=0.0, a1=0.001, b1=1.5, depth=6.0, wt=3.0, wet="00:05:00"):
    L = ["[TITLE]", "groundwater test", "", "[OPTIONS]", "FLOW_UNITS CMS", "INFILTRATION HORTON",
         "FLOW_ROUTING KINWAVE", "START_DATE 05/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 05/01/2026",
         "REPORT_START_TIME 00:00:00", "END_DATE 05/21/2026", "END_TIME 00:00:00", "REPORT_STEP 01:00:00",
         f"WET_STEP {wet}", "DRY_STEP 01:00:00", "ROUTING_STEP 30", "", "[EVAPORATION]", "CONSTANT 4.0", "",
         "[RAINGAGES]", "RG1  INTENSITY  1:00  1.0  TIMESERIES  RAIN", "",
         "[SUBCATCHMENTS]", "S1  RG1  J1  20  0  300  1.0  0", "",
         "[SUBAREAS]", "S1  0.015  0.20  1.5  5.0  25  OUTLET", "",
         "[INFILTRATION]", "S1  80  10  4.0  7  0", "",
         "[AQUIFERS]",
         ";;name por wp fc Ks Kslope Tslope ETu ETs seep Ebot Egw Umc",
         f"AQ1  0.45  0.10  0.25  15  10  15  0.35  2.0  {lc}  0  {wt}  0.30", "",
         "[GROUNDWATER]", f"S1  AQ1  J1  {depth}  {a1}  {b1}  0  0  0  0  {1.5}", "",
         "[JUNCTIONS]", "J1  2.0  2  0  0  0", "", "[OUTFALLS]", "OUT  1.0  FREE  NO", "",
         "[CONDUITS]", "C1  J1  OUT  100  0.013  0  0  0  0", "", "[XSECTIONS]", "C1  CIRCULAR  0.6  0  0  0  1", "",
         "[TIMESERIES]"]
    for h in range(481):
        i = 12.0 if 24 <= h < 36 else (25.0 if 240 <= h < 246 else 0.0)
        L.append(f"RAIN  {h}:00  {i}")
    L += ["", "[REPORT]", "INPUT NO", "SUBCATCHMENTS NONE", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], float(a[2]), *(float(x) for x in a[3:7])) if len(a) > 4 else make(a[1], float(a[2]))
