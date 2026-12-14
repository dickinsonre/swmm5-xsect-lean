#!/usr/bin/env python3
"""Finding 38 deck (SI): water at rest. A 0.6 m pipe, J1 -> J2 -> outfall, invert at
10.0 m, with the outfall held at the starting water level and no inflow, so nothing
should move. Any change in stored volume is created or lost water.
  python3 start_model.py <out.inp> <start depth m> <EXTRAN|SLOT> [slope m per 100 m]"""
import sys
out, y0, sm = sys.argv[1], float(sys.argv[2]), sys.argv[3]
s = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
z1, z2, z3 = 10.0 + 2*s, 10.0 + s, 10.0
open(out, "w").write(f"""[TITLE]
Finding 38: water at rest, start depth {y0} m, {sm}

[OPTIONS]
FLOW_UNITS CMS
FLOW_ROUTING DYNWAVE
SURCHARGE_METHOD {sm}
START_DATE 01/01/2026
START_TIME 00:00:00
END_DATE 01/01/2026
END_TIME 02:00:00
REPORT_STEP 00:15:00
ROUTING_STEP 5
WET_STEP 00:05:00
DRY_STEP 00:05:00

[JUNCTIONS]
J1  {z1}  3.0  {y0 - (z1-10.0):.4f}  0  0
J2  {z2}  3.0  {y0 - (z2-10.0):.4f}  0  0

[OUTFALLS]
OUT  {z3}  FIXED  {10.0 + y0}

[CONDUITS]
C1  J1  J2   100  0.013  0  0  0  0
C2  J2  OUT  100  0.013  0  0  0  0

[XSECTIONS]
C1  CIRCULAR  0.6  0  0  0
C2  CIRCULAR  0.6  0  0  0

[REPORT]
NODES ALL
LINKS ALL
""")
