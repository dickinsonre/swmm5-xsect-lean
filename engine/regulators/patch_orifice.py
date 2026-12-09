# Copy of link.c (EPA SWMM v5.2.4):
#   link_o.c - finding 19's alternative: a bottom orifice whose head is already
#              taken as h1 - h2 (tailwater above the crest) gets no Villemonte
#              factor on top
#   python3 patch_orifice.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "link.c")).read()
a = "    if ( f < 1.0 && h2 > hcrest )\n"
assert s.count(a) == 1
s = s.replace(a, "    if ( f < 1.0 && h2 > hcrest && Orifice[k].type != BOTTOM_ORIFICE )\n")
open(os.path.join(out, "link_o.c"), "w").write(s)
