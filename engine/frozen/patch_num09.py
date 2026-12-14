# Copy of dynwave.c (EPA SWMM v5.2.4) with Caleb Buahin's NUM-09 fix
# (HydroCouple swmm-code-review, OpenSWMM_Code_Review_2026/1-numerical/NUM-09,
# written for 5.3.0 and 6.0.0) ported to 5.2.4:
#   dynwave_num09.c - setNodeDepth sends a surcharged node whose links have no
#                     dq/dh (sumdqdh == 0) to the surface-area update. An outlet's
#                     DUMMY section has yFull = TINY, so a junction drained only
#                     by outlets has a crown 1e-6 ft above its invert, counts as
#                     EXTRAN-surcharged whenever it holds water, and with
#                     dy = dQ / 0 set to 0 its depth froze and its net inflow was
#                     lost. 5.3.0 already does this for storage units (#149);
#                     5.2.4 does not.
#   python3 patch_num09.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dynwave.c")).read()
a = """    // --- if node not surcharged, base depth change on surface area        
    if (!isSurcharged)"""
b = """    // --- if node not surcharged, or none of its links responds to head
    //     (e.g. a junction drained only by outlets), base depth change on
    //     surface area
    if (!isSurcharged || Xnode[i].sumdqdh == 0.0)"""
assert s.count(a) == 1
open(os.path.join(out, "dynwave_num09.c"), "w").write(s.replace(a, b))
