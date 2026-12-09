# Copy of inlet.c (EPA SWMM v5.2.4):
#   inlet_f.c - finding 16's fix: the frontal capture ratio Rf is not allowed
#               below 0, as the curb inlet's efficiency already is not
#   python3 patch_inlet.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "inlet.c")).read()
a = "    if (V > Vo) Rf = 1.0 - 0.09 * (V - Vo);                //HEC-22 Eq(4-18)\n"
assert s.count(a) == 1
s = s.replace(a, a + "    if (Rf < 0.0) Rf = 0.0;\n")
open(os.path.join(out, "inlet_f.c"), "w").write(s)

# inlet_s.c - finding 31's test fix: the on-sag limit that non-DW routing
#             already applies (captured flow no more than the bypass node's
#             inflow plus stored water / step) is applied under dynamic wave
#             too, with a junction's stored water taken as depth x surface area.
s3 = open(os.path.join(src, "inlet.c")).read()
a = """        if (RouteModel != DW && getInletPlacement(inlet, j) == ON_SAG)
        {
            q = Node[j].newVolume / tStep;
"""
assert s3.count(a) == 1
s3 = s3.replace(a, """        if (getInletPlacement(inlet, j) == ON_SAG)
        {
            q = Node[j].newVolume / tStep;
            if (RouteModel == DW && Node[j].type != STORAGE)
                q = Node[j].newDepth * node_getSurfArea(j, Node[j].newDepth) / tStep;
""")
open(os.path.join(out, "inlet_s.c"), "w").write(s3)
