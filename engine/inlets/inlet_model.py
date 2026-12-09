# Street inlet test deck (SI: CMS, m). A steep street conduit carries a large
# ramped flow past an on-grade grate inlet that drains to a sewer junction.
#   python3 inlet_model.py <out.inp> street_slope grate_type [peak_cms]
import sys
def make(path, slope, gtype, peak=1.5):
    drop = 100 * slope
    grate = f"G1  GRATE  0.9  0.6  {gtype}" + ("  0.5  0.3" if gtype == "GENERIC" else "")
    L = ["[TITLE]", f"grate on a {slope*100:.0f}% street", "", "[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE",
         "START_DATE 01/01/2026", "START_TIME 00:00:00", "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00",
         "END_DATE 01/01/2026", "END_TIME 02:00:00", "REPORT_STEP 00:01:00", "ROUTING_STEP 1", "VARIABLE_STEP 0", "",
         "[JUNCTIONS]", f"J1  {20 + drop:.2f}  0.3  0  0  0", "J2  20  0.3  0  0  0", "M1  17  3  0  0  0", "",
         "[OUTFALLS]", "OUT  16.5  FREE  NO", "OUT2  19.9  FREE  NO", "",
         "[CONDUITS]", "S1  J1  J2  100  0.016  0  0  0  0", "S2  J2  OUT2  10  0.016  0  0  0  0",
         "P1  M1  OUT  50  0.013  0  0  0  0", "",
         "[XSECTIONS]", "S1  STREET  ST1", "S2  STREET  ST1", "P1  CIRCULAR  0.9  0  0  0  1", "",
         "[STREETS]", "ST1  8  0.15  2  0.016", "",
         "[INLETS]", grate, "",
         "[INLET_USAGE]", "S1  G1  M1  1  0  0  0  0  ON_GRADE", "",
         "[INFLOWS]", "J1  FLOW  RAMP  FLOW  1.0  1.0", "",
         "[TIMESERIES]", "RAMP  0:00  0.0", f"RAMP  2:00  {peak}", "",
         "[REPORT]", "INPUT NO", "NODES NONE", "LINKS NONE", ""]
    open(path, "w").write("\n".join(L))
if __name__ == "__main__":
    a = sys.argv
    make(a[1], float(a[2]), a[3], float(a[4]) if len(a) > 4 else 1.5)
