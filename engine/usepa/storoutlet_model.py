# #210 deck (SI): a closed storage tank (2 m deep, 500 m2, may surcharge 10 m)
# with an outlet whose rating caps the release at 0.4 m3/s, fed 1.0 m3/s for
# 2 h, then nothing; 12 h run. Surcharge method EXTRAN or SLOT.
#   python3 storoutlet_model.py <out.inp> EXTRAN|SLOT
import sys
m = sys.argv[2]
L = ["[OPTIONS]", "FLOW_UNITS CMS", "FLOW_ROUTING DYNWAVE", f"SURCHARGE_METHOD {m}", "START_DATE 01/01/2026", "START_TIME 00:00:00",
     "REPORT_START_DATE 01/01/2026", "REPORT_START_TIME 00:00:00", "END_DATE 01/01/2026", "END_TIME 12:00:00",
     "REPORT_STEP 00:15:00", "ROUTING_STEP 5", "VARIABLE_STEP 0", "", "[JUNCTIONS]", "J1  12  3  0  0  0", "",
     "[STORAGE]", "ST  10  2  0  FUNCTIONAL  0  0  500  10  0", "", "[OUTFALLS]", "OUT  5  FREE  NO", "",
     "[CONDUITS]", "C1  J1  ST  50  0.013  0  0  0  0", "", "[OUTLETS]", "OL  ST  OUT  0  TABULAR/HEAD  RATE  NO", "",
     "[XSECTIONS]", "C1  CIRCULAR  1.0  0  0  0  1", "", "[CURVES]", "RATE  RATING  0  0", "RATE  0.5  0.2", "RATE  1  0.3", "RATE  2  0.4", "RATE  20  0.4", "",
     "[INFLOWS]", "J1  FLOW  IN  FLOW  1.0  1.0", "", "[TIMESERIES]", "IN  0:00  1.0", "IN  2:00  1.0", "IN  2:01  0", "IN  12:00  0", "",
     "[REPORT]", "INPUT NO", "NODES ST", "LINKS NONE", ""]
open(sys.argv[1], "w").write("\n".join(L))
