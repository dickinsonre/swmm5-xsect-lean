# #227 deck (SI): three junctions listed before three storage units, so each
# storage node's node index differs from its storage index; CONICAL, PYRAMIDAL
# and a nonlinear FUNCTIONAL shape (the shapes storage_getDepth solves by Newton).
#   python3 storage_model.py <out.inp> CMS|CFS
import sys
u = sys.argv[2]
L = ["[OPTIONS]", f"FLOW_UNITS {u}", "FLOW_ROUTING DYNWAVE", "START_DATE 01/01/2026", "START_TIME 00:00:00",
     "END_DATE 01/01/2026", "END_TIME 00:10:00", "ROUTING_STEP 5", "", "[JUNCTIONS]",
     "J1  10  2  0  0  0", "J2  10  2  0  0  0", "J3  10  2  0  0  0", "", "[STORAGE]",
     "ST1  5  4  0  CONICAL  10  20  1  0  0", "ST2  5  4  0  PYRAMIDAL  10  20  1  0  0",
     "ST3  5  4  0  FUNCTIONAL  50  1.6  10  0  0", "", "[OUTFALLS]", "OUT  0  FREE  NO", "",
     "[CONDUITS]", "C1  J1  ST1  50  0.013  0  0  0  0", "C2  J2  ST2  50  0.013  0  0  0  0", "C3  J3  ST3  50  0.013  0  0  0  0",
     "C4  ST1  OUT  50  0.013  0  0  0  0", "C5  ST2  OUT  50  0.013  0  0  0  0", "C6  ST3  OUT  50  0.013  0  0  0  0", "",
     "[XSECTIONS]"] + [f"C{i}  CIRCULAR  0.5  0  0  0  1" for i in range(1, 7)] + [""]
open(sys.argv[1], "w").write("\n".join(L))
