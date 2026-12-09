# Copy of dynwave.c (EPA SWMM v5.2.4):
#   dynwave_f.c - finding 6's sharing rule: a pump never takes more than the
#                 water left at its wet well after the outflows already
#                 assigned there in this trial (inflow + stored volume / dt
#                 - outflow so far). First come, first served: conserving,
#                 still order dependent (see Stage4.lean for the proportional rule).
#   python3 patch_pumps.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dynwave.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "    if ( Node[j].type == STORAGE ) return node_getMaxOutflow(j, q, dt); \n",
  "    if ( Node[j].type == STORAGE )\n"
  "        return MIN(node_getMaxOutflow(j, q, dt),\n"
  "                   MAX(0.0, Node[j].inflow + Node[j].oldVolume / dt - Node[j].outflow));\n")
s = edit(s, "         if ( y <= 0.0 ) return Node[j].inflow;\n",
            "         if ( y <= 0.0 ) return MAX(0.0, Node[j].inflow - Node[j].outflow);\n")
open(os.path.join(out, "dynwave_f.c"), "w").write(s)
