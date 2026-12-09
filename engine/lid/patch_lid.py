# Copy of lidproc.c (EPA SWMM v5.2.4):
#   lidproc_f.c - finding 12's fix: roofFluxRates keeps the overflow rate it
#                 computes when the surface roughness is 0
#   python3 patch_lid.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "lidproc.c")).read()
a = "    else getSurfaceOverflowRate(&surfaceDepth);\n"
assert s.count(a) == 1
s = s.replace(a, "    else SurfaceOutflow = getSurfaceOverflowRate(&surfaceDepth);\n")
open(os.path.join(out, "lidproc_f.c"), "w").write(s)
