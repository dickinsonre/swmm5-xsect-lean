# Roadway weir test deck (SI: CMS, m). Two ponds joined only by a road
# embankment (paved, 10 m wide road, 30 m long crest). The upstream pond gets
# a 2-hour inflow; the downstream pond's only outlet is a weir 3.9 m up that
# the water never reaches, so after the inflow
# stops the two levels should settle and the flow over the road go to zero.
#   python3 roadway_model.py <out.inp> PAVED|GRAVEL
import sys
def make(path, surf="PAVED"):
    L = ["[TITLE]", "roadway weir between two ponds", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 08:00:00", "REPORT_STEP 00:01:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[STORAGE]", "UP  10  4  0.5  FUNCTIONAL  0  0  3000  0  0", "DN  10  4  0.5  FUNCTIONAL  0  0  3000  0  0", "",
         "[OUTFALLS]", "OUT  10  FREE  NO", "",
         "[WEIRS]", f"R1  UP  DN  ROADWAY  1.0  1.84  NO  0  0  NO  10  {surf}",
         "R2  DN  OUT  TRANSVERSE  3.9  1.84  NO  0  0  NO", "",
         "[XSECTIONS]", "R1  RECT_OPEN  2.0  30  0  0", "R2  RECT_OPEN  0.1  1  0  0", "",
         "[INFLOWS]", "UP  FLOW  PULSE  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "PULSE  0:00  0.5", "PULSE  2:00  0.5", "PULSE  2:01  0.0", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    make(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "PAVED")
