# Culvert test deck (SI: CMS, m). A pond fills through a 0.9 m circular
# culvert, 30 m long on a given slope, to a free outfall; inflow ramps from 0
# to 2.5 m3/s over 6 hours.
#   python3 culvert_model.py <out.inp> culvert_code slope
import sys
def make(path, code, slope):
    drop = 30 * slope
    L = ["[TITLE]", f"culvert code {code}, slope {slope}", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 06:00:00", "REPORT_STEP 00:05:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[STORAGE]", "UP  10  6  0  FUNCTIONAL  0  0  300  0  0", "",
         "[OUTFALLS]", f"OUT  {10 - drop:.3f}  FREE  NO", "",
         "[CONDUITS]", "C1  UP  OUT  30  0.013  0  0  0  0", "",
         "[XSECTIONS]", f"C1  CIRCULAR  0.9  0  0  0  1  {code}", "",
         "[INFLOWS]", "UP  FLOW  RAMP  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "RAMP  0:00  0.0", "RAMP  6:00  2.5", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], int(sys.argv[2]), float(sys.argv[3]))
