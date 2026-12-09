# Copy of dwflow.c (EPA SWMM v5.2.4):
#   dwflow_f.c - finding 5's alternative: above the crown, a conduit's area is
#                the full area plus the integral of the slot width over depth
#                (Simpson's rule, 64 panels), so area never falls as head rises
#   python3 patch_slot.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "dwflow.c")).read()
a = "    if ( y >= xsect->yFull ) return xsect->aFull + (y - xsect->yFull) * wSlot;\n"
assert s.count(a) == 1
s = s.replace(a,
"    if ( y >= xsect->yFull )\n"
"    {\n"
"        double yF = xsect->yFull, W = xsect->wMax, y1, h, sum, z; int i, n = 64;\n"
"    if ( SurchargeMethod != SLOT || xsect_isOpen(xsect->type) )\n"
"            return xsect->aFull + (y - yF) * wSlot;\n"
"        y1 = MIN(y, 1.78 * yF);\n"
"        h = (y1 - yF) / n; sum = 0.0;\n"
"        for (i = 0; i <= n; i++)\n"
"        {\n"
"            z = (yF + i * h) / yF;\n"
"            sum += ((i == 0 || i == n) ? 1.0 : (i % 2 ? 4.0 : 2.0)) * W * 0.5423 * exp(-pow(z, 2.4));\n"
"        }\n"
"        return xsect->aFull + sum * h / 3.0 + (y > y1 ? (y - y1) * 0.01 * W : 0.0);\n"
"    }\n")
open(os.path.join(out, "dwflow_f.c"), "w").write(s)

# dwflow_g.c - the integrated slot area for storage (conduit volume) only;
#              the momentum equation uses areas capped at the full area,
#              so the slot adds no conveyance
g = s
a = "    rMid = getHydRad(xsect, yMid);\n"
assert g.count(a) == 1
g = g.replace(a, a +
"    a1v = a1; a2v = a2;\n"
"    if ( SurchargeMethod == SLOT && !xsect_isOpen(xsect->type) )\n"
"    {   aMid = MIN(aMid, xsect->aFull); a1 = MIN(a1, xsect->aFull); a2 = MIN(a2, xsect->aFull);\n"
"        }\n")
d = "    double a1, a2;"
assert g.count(d) == 1
g = g.replace(d, "    double a1v, a2v, a1, a2;")
b = "    aMid = (a1 + a2) / 2.0;\n"
assert g.count(b) == 1
g = g.replace(b, "    aMid = (a1v + a2v) / 2.0;\n")
open(os.path.join(out, "dwflow_g.c"), "w").write(g)
