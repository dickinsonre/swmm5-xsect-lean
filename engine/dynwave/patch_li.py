# Copies of dwflow.c and dynwave.c (EPA SWMM v5.2.4) that record, for the
# Lean linkFlow and initNode checks:
#   dwflow_l.c  - L records: node depths, inverts, link offsets, yFull, the
#                 slot flag, and the y1, y2 the C code hands to findSurfArea
#   dynwave_i.c - N records: newLatFlow, losses, and the inflow, outflow and
#                 sumdqdh initNodeStates leaves (ALLOW_PONDING NO)
#   python3 patch_li.py <swmm>/src/solver <outdir>     (set LPROBE=<file> NPROBE=<file>; run on one thread)
import sys, os
src, out = sys.argv[1], sys.argv[2]
def patch(name, new, edits):
    s = open(os.path.join(src, name)).read()
    for a, b in edits:
        assert s.count(a) == 1, (name, a)
        s = s.replace(a, b)
    open(os.path.join(out, new), "w").write(s)
def hdr(var):
    return ('#include "headers.h"\n', '#include "headers.h"\n#include <stdio.h>\n#include <stdlib.h>\n'
       'static FILE* lip(void) { static FILE* f = NULL; static int t = 0; if (!t) { t = 1; if (getenv("%s")) f = fopen(getenv("%s"), "w"); } return f; }\n' % (var, var))
patch("dwflow.c", "dwflow_l.c", [hdr("LPROBE"),
  ("    // -- get area from solution at previous time step\n",
   "    if (lip()) fprintf(lip(), \"L %a %a %a %a %a %a %a %d %a %a\\n\", Node[n1].newDepth, Node[n1].invertElev, Link[j].offset1,\n"
   "        Node[n2].newDepth, Node[n2].invertElev, Link[j].offset2, xsect->yFull, SurchargeMethod == SLOT, y1, y2);\n"
   "    // -- get area from solution at previous time step\n")])
patch("dynwave.c", "dynwave_i.c", [hdr("NPROBE"),
  ("        Xnode[i].sumdqdh = 0.0;\n    }\n}\n",
   "        Xnode[i].sumdqdh = 0.0;\n"
   "        if (lip()) fprintf(lip(), \"N %a %a %a %a %a\\n\", Node[i].newLatFlow, Node[i].losses, Node[i].inflow, Node[i].outflow, Xnode[i].sumdqdh);\n"
   "    }\n}\n")])
