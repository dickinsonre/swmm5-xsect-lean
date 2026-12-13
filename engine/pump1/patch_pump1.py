# Copy of dynwave.c (EPA SWMM v5.2.4):
#   dynwave_p1.c - finding 37's fix: in getModPumpFlow a Type 1 pump on a
#                  junction is limited to the inflow plus the stored volume
#                  even when the junction's fullVolume is 0. Stock passes it
#                  to node_getMaxOutflow, which limits only nodes with
#                  fullVolume > 0, so a pump on a zero-depth well pumps its
#                  curve rate out of nothing. Same result as stock whenever
#                  fullVolume > 0. node_getMaxOutflow itself is left alone:
#                  under kinematic wave it also limits every conduit.
#   python3 patch_pump1.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dynwave.c")).read()
a = """      case TYPE1_PUMP:
        return node_getMaxOutflow(j, q, dt);
"""
b = """      case TYPE1_PUMP:
        return MAX(0.0, MIN(q, Node[j].inflow + Node[j].oldVolume / dt));
"""
assert s.count(a) == 1
open(os.path.join(out, "dynwave_p1.c"), "w").write(s.replace(a, b))
