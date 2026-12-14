# Copy of dynwave.c (EPA SWMM v5.2.4):
#   dynwave_sc.c - finding 6, storage form: getModPumpFlow limits a pump on a
#                  storage node to inflow + stored volume / dt but does not
#                  subtract what already leaves the node this step (other links,
#                  pumps handled earlier, losses), so it can pump water the node
#                  does not have. The same holds for a Type 2-4 pump on a junction
#                  that would run dry: stock hands it the junction's whole
#                  inflow. The fix subtracts Node[j].outflow in both. Water is
#                  conserved; the result still depends on link order when two
#                  pumps share a well (the full proportional rule is in
#                  patches/experimental/02-f06_pumps.patch).
#   python3 patch_storcap.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dynwave.c")).read()
a = "    if ( Node[j].type == STORAGE ) return node_getMaxOutflow(j, q, dt); "
b = """    if ( Node[j].type == STORAGE )
        return MAX(0.0, MIN(q, Node[j].inflow - Node[j].outflow +
                               Node[j].oldVolume / dt));"""
assert s.count(a) == 1
s = s.replace(a, b)
a2 = "         if ( y <= 0.0 ) return Node[j].inflow;"
b2 = "         if ( y <= 0.0 ) return MAX(0.0, Node[j].inflow - Node[j].outflow);"
assert s.count(a2) == 1
open(os.path.join(out, "dynwave_sc.c"), "w").write(s.replace(a2, b2))
