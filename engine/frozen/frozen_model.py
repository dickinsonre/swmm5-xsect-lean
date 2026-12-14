#!/usr/bin/env python3
"""Finding 39 deck (SI): junction J1, with no conduit, takes a steady inflow and
drains through an outlet (rating curve q = c * h^0.5) to J2, which drains through a
0.6 m pipe to an outfall. 3 h, 10 s step.
  python3 frozen_model.py <out.inp> <outlet coeff> <J1 start depth m> <EXTRAN|SLOT> [pipe]
'pipe' adds a short 0.3 m inflow pipe from J0 to J1 (J1 then has a real crown)."""
import sys
out, c, y0, sm = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
pipe = len(sys.argv) > 5 and sys.argv[5] == "pipe"
inflow_node = "J0" if pipe else "J1"
j0 = "J0  101.0  3.0  0  0  0\n" if pipe else ""
c0 = "C0  J0  J1  20  0.013  0  0  0  0\n" if pipe else ""
x0 = "C0  CIRCULAR  0.3  0  0  0\n" if pipe else ""
open(out, "w").write(f"""[TITLE]
Finding 39: junction drained only by an outlet

[OPTIONS]
FLOW_UNITS CMS
FLOW_ROUTING DYNWAVE
SURCHARGE_METHOD {sm}
START_DATE 01/01/2026
START_TIME 00:00:00
END_DATE 01/01/2026
END_TIME 03:00:00
REPORT_STEP 00:15:00
ROUTING_STEP 10
WET_STEP 00:05:00
DRY_STEP 00:05:00

[JUNCTIONS]
{j0}J1  100.0  4.0  {y0}  0  0
J2   99.0  2.0  0  0  0

[OUTFALLS]
OUT  98.0  FREE

[CONDUITS]
{c0}C2  J2  OUT  100  0.013  0  0  0  0

[XSECTIONS]
{x0}C2  CIRCULAR  0.6  0  0  0

[OUTLETS]
OL1  J1  J2  0  FUNCTIONAL/DEPTH  {c}  0.5  NO

[INFLOWS]
{inflow_node}  FLOW  ""  FLOW  1.0  1.0  0.05

[REPORT]
NODES J1
""")
