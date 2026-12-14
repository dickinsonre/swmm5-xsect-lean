#!/usr/bin/env python3
"""Finding 40 deck (SI): no inflow. One 1.5 m circular conduit, 1000 m long, from J1
to outfall OUT. The outfall stage (TIMESERIES) moves from s0 to s1 over 2 h and stays.
  python3 wedge_model.py <out.inp> <drop m> <s0 m> <s1 m> [junction]
"junction" puts junction J2 and a 10 m level conduit C2 between C1 and the outfall.
With a 10 m drop the backwater from a 1.2 m stage reaches only 120 m up the conduit."""
import sys
out, drop, s0, s1 = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
jn = len(sys.argv) > 5 and sys.argv[5] == "junction"
j2 = "J2  10.0  3.0  0  0  0\n" if jn else ""
c1 = "C1  J1  J2   1000  0.013  0  0  0  0\nC2  J2  OUT  10  0.013  0  0  0  0" if jn else "C1  J1  OUT  1000  0.013  0  0  0  0"
x2 = "\nC2  CIRCULAR  1.5  0  0  0" if jn else ""
open(out, "w").write(f"""[TITLE]
Finding 40: a steep conduit with a moving outfall stage, no inflow

[OPTIONS]
FLOW_UNITS CMS
FLOW_ROUTING DYNWAVE
START_DATE 01/01/2026
START_TIME 00:00:00
END_DATE 01/01/2026
END_TIME 04:00:00
REPORT_STEP 00:15:00
ROUTING_STEP 5
WET_STEP 00:05:00
DRY_STEP 00:05:00

[JUNCTIONS]
J1  {10.0 + drop}  3.0  0  0  0
{j2}
[OUTFALLS]
OUT  10.0  TIMESERIES  STAGE

[CONDUITS]
{c1}

[XSECTIONS]
C1  CIRCULAR  1.5  0  0  0{x2}

[TIMESERIES]
STAGE  0:00  {10.0 + s0}
STAGE  2:00  {10.0 + s1}
STAGE  4:00  {10.0 + s1}

[REPORT]
LINKS C1
""")
