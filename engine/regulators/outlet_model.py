# Outlet draining a surcharged junction (SI: CMS, m). J1 (1.5 m deep, may
# surcharge 3 m) receives a 2-hour pulse larger than its outlet passes; the
# outlet's rating is Q = coeff * head^0.5 to a free outfall.
#   python3 outlet_model.py <out.inp> coeff routing_step_s
import sys
def make(path, coeff, step):
    L = ["[TITLE]", "outlet from a surcharged junction", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 04:00:00", "REPORT_STEP 00:01:00", f"ROUTING_STEP {step}", "VARIABLE_STEP 0", "",
         "[JUNCTIONS]", "J0  12  2  0  0  0", "J1  10  1.5  0  3  0", "", "[OUTFALLS]", "OUT  8  FREE  NO", "",
         "[CONDUITS]", "C0  J0  J1  100  0.013  0  0  0  0", "", "[XSECTIONS]", "C0  CIRCULAR  1.2  0  0  0  1", "",
         "[OUTLETS]", f"Q1  J1  OUT  0  FUNCTIONAL/DEPTH  {coeff}  0.5  NO", "",
         "[INFLOWS]", "J0  FLOW  PULSE  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "PULSE  0:00  0.1", "PULSE  0:30  1.5", "PULSE  2:30  1.5", "PULSE  3:00  0.1", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], float(a[2]), a[3])
