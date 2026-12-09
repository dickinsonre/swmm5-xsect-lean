# Copy of qualrout.c (EPA SWMM v5.2.4):
#   qualrout_p.c - records the inputs and output of every getMixedQual and
#                  getReactedQual call
#   python3 patch_qual.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "qualrout.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\nFILE* QPROBE = NULL;\n")
s = edit(s, "double getMixedQual(double c, double v1, double wIn, double qIn, double tStep)\n",
 "static double getMixedQual_o(double c, double v1, double wIn, double qIn, double tStep);\n"
 "double getMixedQual(double c, double v1, double wIn, double qIn, double tStep)\n"
 "{ double r = getMixedQual_o(c, v1, wIn, qIn, tStep);\n"
 "  if (QPROBE) fprintf(QPROBE, \"M %a %a %a %a %a %a\\n\", c, v1, wIn, qIn, tStep, r); return r; }\n"
 "static double getMixedQual_o(double c, double v1, double wIn, double qIn, double tStep)\n")
s = edit(s, "double getReactedQual(int p, double c, double v1, double tStep)\n",
 "static double getReactedQual_o(int p, double c, double v1, double tStep);\n"
 "double getReactedQual(int p, double c, double v1, double tStep)\n"
 "{ double m0 = 0, r; if (QPROBE) m0 = 0; r = getReactedQual_o(p, c, v1, tStep);\n"
 "  if (QPROBE) fprintf(QPROBE, \"R %a %a %a %a %a\\n\", Pollut[p].kDecay, c, v1, tStep, r); return r; }\n"
 "static double getReactedQual_o(int p, double c, double v1, double tStep)\n")
open(os.path.join(out, "qualrout_p.c"), "w").write(s)
