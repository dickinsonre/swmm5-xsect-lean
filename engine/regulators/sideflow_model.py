# Side-flow weir in reverse flow (SI: CMS, m). Node DN is filled and drains
# back over a side-flow weir into UP, whose level is held above the crest by a
# fixed outfall, so the weir runs reversed and submerged. Same layout as
# reg_model.py, flow direction swapped by putting the inflow downstream.
#   python3 sideflow_model.py <out.inp> tailwater_above_crest_m
import sys
def make(path, tw):
    L = ["[TITLE]", "side-flow weir, reverse flow", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 06:00:00", "REPORT_STEP 00:01:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[STORAGE]", f"UP  10  4  {0.5 + tw:.3f}  FUNCTIONAL  0  0  5000  0  0", "DN  10  4  0  FUNCTIONAL  0  0  400  0  0", "",
         "[OUTFALLS]", f"OUT  10  FIXED  {10.5 + tw:.3f}  NO", "",
         "[WEIRS]", "R1  UP  DN  SIDEFLOW  0.5  1.84  NO  0  0  NO", "",
         "[CONDUITS]", "C2  UP  OUT  50  0.013  0  0  0  0", "",
         "[XSECTIONS]", "R1  RECT_OPEN  1.0  2.0  0  0", "C2  CIRCULAR  1.5  0  0  0  1", "",
         "[INFLOWS]", "DN  FLOW  RAMP  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "RAMP  0:00  0.0", "RAMP  6:00  1.0", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], float(sys.argv[2]))
