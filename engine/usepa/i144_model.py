# USEPA #144: custom horizontal ellipses (SI), H = 1.0 m with three widths, the same
# three as vertical ellipses (W = 1.0 m, three heights), plus a
# standard size (code 12, 53 x 83 in) as control. Writes an .inp whose report
# Cross Section Summary gives each conduit's full area, hydraulic radius and full flow.
import sys
W = [("E120", 1.2), ("E156", 1.5636), ("E200", 2.0), ("V120", 1.2), ("V156", 1.5636), ("V200", 2.0)]
L = ["[TITLE]", "USEPA #144 custom horizontal ellipse full area (SI)", "", "[OPTIONS]", "FLOW_UNITS CMS",
     "FLOW_ROUTING DYNWAVE", "START_DATE 01/01/2024", "START_TIME 00:00:00", "END_DATE 01/01/2024", "END_TIME 00:10:00",
     "REPORT_STEP 00:05:00", "ROUTING_STEP 0:00:05", "", "[JUNCTIONS]"]
L += [f"J{n}  10  3  0  0  0" for n, _ in W + [("STD", 0)]]
L += ["", "[OUTFALLS]"] + [f"O{n}  9  FREE" for n, _ in W + [("STD", 0)]]
L += ["", "[CONDUITS]"] + [f"{n}  J{n}  O{n}  100  0.013  0  0  0  0" for n, _ in W + [("STD", 0)]]
L += ["", "[XSECTIONS]"] + [f"{n}  HORIZ_ELLIPSE  1.0  {w}  0  0  1" if n[0] == "E" else f"{n}  VERT_ELLIPSE  {w}  1.0  0  0  1" for n, w in W] + ["STD  HORIZ_ELLIPSE  1.346  2.108  12  0  1"]
L += ["", "[REPORT]", "INPUT YES", ""]
open(sys.argv[1], "w").write("\n".join(L) + "\n")
