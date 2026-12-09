# Bottom orifice test deck (SI: CMS, m). An upstream storage drains through a
# 0.3 m circular bottom orifice in its floor into a downstream storage held
# above the orifice crest by a fixed-stage outfall; inflow ramps 0 to 0.3 m3/s.
#   python3 bottom_model.py <out.inp> tailwater_above_crest_m
import sys
def make(path, tw):
    L = ["[TITLE]", "bottom orifice", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 06:00:00", "REPORT_STEP 00:01:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[STORAGE]", "UP  10  4  0  FUNCTIONAL  0  0  100  0  0", f"DN  9  4  {1 + tw:.3f}  FUNCTIONAL  0  0  5000  0  0", "",
         "[OUTFALLS]", f"OUT  9  FIXED  {10 + tw:.3f}  NO", "",
         "[ORIFICES]", "R1  UP  DN  BOTTOM  0  0.6  NO  0", "",
         "[CONDUITS]", "C2  DN  OUT  50  0.013  0  0  0  0", "",
         "[XSECTIONS]", "R1  CIRCULAR  0.3  0  0  0", "C2  CIRCULAR  1.5  0  0  0  1", "",
         "[INFLOWS]", "UP  FLOW  RAMP  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "RAMP  0:00  0.0", "RAMP  6:00  0.3", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], float(sys.argv[2]))
