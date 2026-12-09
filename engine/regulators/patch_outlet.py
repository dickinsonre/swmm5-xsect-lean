# Copy of link.c (EPA SWMM v5.2.4):
#   link_q.c - gives an outlet a dqdh (a one-sided difference of its rating),
#              so it counts in a surcharged node's sumdqdh like other links
#   python3 patch_outlet.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "link.c")).read()
a = "    return dir * Link[j].setting * outlet_getFlow(k, head);\n"
assert s.count(a) == 1
s = s.replace(a, "    { double q0_ = outlet_getFlow(k, head), dh_ = 0.001 * MAX(head, 0.01);\n"
                 "      Link[j].dqdh = Link[j].setting * fabs(outlet_getFlow(k, head + dh_) - q0_) / dh_;\n"
                 "      return dir * Link[j].setting * q0_; }\n")
open(os.path.join(out, "link_q.c"), "w").write(s)
