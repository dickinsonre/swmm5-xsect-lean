# Copy of routing.c (EPA SWMM v5.2.4) for finding 40 (experimental):
#   routing_oe.c - under dynamic wave, an outfall's depth is imposed, not solved
#                  from continuity, so the water a conduit books at its outfall
#                  end (half its length times its end area) changes with the
#                  outfall stage without any booked flow. removeOutflows books
#                  that change as flow through the outfall. Node, link and
#                  subcatchment results are unchanged; the continuity table and
#                  the system series of external inflow, lateral inflow and
#                  outfall flow change.
#   python3 patch_outfallend.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(src, "routing.c")).read()
blk = open(os.path.join(here, "outfallend_block.c")).read()
a = "    for ( i = 0; i < Nobjects[NODE]; i++ )\n    {\n        // --- accumulate inflow volume"
assert s.count(a) == 1
open(os.path.join(out, "routing_oe.c"), "w").write(s.replace(a, blk + a))
