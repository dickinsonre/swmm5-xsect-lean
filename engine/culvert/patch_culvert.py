# Copy of culvert.c (EPA SWMM v5.2.4):
#   culvert_f.c - finding 14's fix: the mitered-inlet slope term is 0.7*S
#                 (HDS-5's +0.7S), not 7.0*S
#   python3 patch_culvert.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "culvert.c")).read()
a = "    case 46: culvert.scf = -7.0 * Conduit[k].slope; break;\n"
assert s.count(a) == 1
open(os.path.join(out, "culvert_f.c"), "w").write(s.replace(a, "    case 46: culvert.scf = -0.7 * Conduit[k].slope; break;\n"))
