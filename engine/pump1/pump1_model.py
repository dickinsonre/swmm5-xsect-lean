#!/usr/bin/env python3
"""Finding 37 deck (SI): a Type 1 pump on a wet-well junction.
  python3 pump1_model.py <out.inp> <maxdepth_m> <inflow_m3s>
maxdepth 0 with no conduit on the well leaves fullDepth, and so fullVolume, at 0;
node_getMaxOutflow then never limits the pump."""
import sys
out, ymax, qin = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
inflow = f"[INFLOWS]\nWW  FLOW  \"\"  FLOW  1.0  1.0  {qin}\n\n" if qin > 0 else ""
open(out, "w").write(f"""[TITLE]
Finding 37: Type 1 pump on a wet well with no full volume

[OPTIONS]
FLOW_UNITS CMS
FLOW_ROUTING DYNWAVE
START_DATE 01/01/2026
START_TIME 00:00:00
END_DATE 01/01/2026
END_TIME 06:00:00
REPORT_STEP 00:15:00
ROUTING_STEP 10
WET_STEP 00:05:00
DRY_STEP 00:05:00

[JUNCTIONS]
WW   10.0  {ymax}  0  0  0
J2   12.0  2.0   0  0  0

[OUTFALLS]
OUT  10.0  FREE

[CONDUITS]
C1   J2  OUT  100  0.013  0  0  0  0

[XSECTIONS]
C1  CIRCULAR  0.6  0  0  0

[PUMPS]
P1   WW  J2  PC1  ON  0  0

[CURVES]
PC1  PUMP1  0    0.05
PC1         10   0.10

{inflow}[REPORT]
NODES ALL
LINKS ALL
""")
