# Copy of link.c (EPA SWMM v5.2.4):
#   link_f.c - finding 18's fix: a V-notch weir that is partly open has a
#              rectangular central section, so its submergence correction uses
#              the 1.5 exponent, as weir_getFlow's flow equation does; so does a
#              side-flow weir in reverse flow, whose q1 is the transverse L h^1.5
#   python3 patch_weir.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "link.c")).read()
a = "        q1 *= pow( (1.0 - pow(ratio, weirPower[Weir[k].type])), 0.385);\n"
assert s.count(a) == 1
s = s.replace(a, "        q1 *= pow( (1.0 - pow(ratio, ((Weir[k].type == VNOTCH_WEIR && Link[j].setting < 1.0) ||\n"
                 "            (Weir[k].type == SIDEFLOW_WEIR && dir < 0.0)) ?\n"
                 "            1.5 : weirPower[Weir[k].type])), 0.385);\n")
open(os.path.join(out, "link_f.c"), "w").write(s)
