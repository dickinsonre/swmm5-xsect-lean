# Copy of link.c (EPA SWMM v5.2.4):
#   link_p3.c - finding 32's test fix: a Type 3 pump curve that rises with
#               head gives a negative dq/dh (link.c reverses the curve's slope,
#               assuming flow falls as head rises); the negative value is not
#               added to the end nodes' sum of dq/dh.
#   python3 patch_pump3.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "link.c")).read()
a = """          Link[j].dqdh = -table_getSlope(&Curve[m], head) *
              UCF(LENGTH) / UCF(FLOW) / s;
"""
assert s.count(a) == 1
s = s.replace(a, a + "          if ( Link[j].dqdh < 0.0 ) Link[j].dqdh = 0.0;\n")
open(os.path.join(out, "link_p3.c"), "w").write(s)
