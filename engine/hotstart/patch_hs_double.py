# Copy of hotstart.c (EPA SWMM v5.2.4), for an experiment, not a fix:
#   hotstart_d.c - node and link routing states written and read as doubles
#                  instead of floats (both ends changed, so files from this
#                  build are not compatible with stock). If the differences
#                  after a restart disappear, single precision is their cause.
#   python3 patch_hs_double.py <swmm>/src/solver <outdir>
import sys, os, re
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "hotstart.c")).read()
a = s.index("void  saveRouting()"); b = s.index("void readRouting()"); c = s.index("void  saveRunoff(void)")
save = s[a:b].replace("float x[3];", "double x[3];").replace("sizeof(float)", "sizeof(double)").replace("(float)", "")
read = s[b:c]
k = read.index("    // --- read node states")
read = read[:k].replace("    float x;\n", "    float x;\n    double xd;\n") + \
       read[k:].replace("readFloat(&x, f)", "readDouble(&xd, f)").replace("= x;", "= xd;").replace("Link[i].targetSetting = x;", "Link[i].targetSetting = xd;")
s = s[:a] + save + read + s[c:]
assert "readDouble(&xd, f)" in s and "sizeof(double), 3" in s
open(os.path.join(out, "hotstart_d.c"), "w").write(s)
