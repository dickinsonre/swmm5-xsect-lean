# Copy of rdii.c (EPA SWMM v5.2.4):
#   rdii_p.c - records the unit hydrograph's parameters, then at every RDII step the group's convolution result
#              (UHGroup[0].rdii, in/hr per unit area) and node 0's flow as saved
#              to the RDII file (REAL4, cfs), and at the end the two totals
#              behind the report's RDII Ratio
#   rdii_m.c - the same probe, plus finding 23's fix (rain tagged with its own month)
#   python3 patch_rdii.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "rdii.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\nFILE* RDPROBE = NULL;\n")
s = edit(s, "            hasRdii = getNodeRdii();\n",
            "            hasRdii = getNodeRdii();\n"
            "            if (RDPROBE) { int n_; fprintf(RDPROBE, \"S %.0f %a %a\\n\", elapsedTime, UHGroup[0].rdii, (double)RdiiNodeFlow[0]);\n"
            "              fprintf(RDPROBE, \"N %.0f\", elapsedTime); for (n_ = 0; n_ < NumRdiiNodes; n_++) fprintf(RDPROBE, \" %s %a\", Node[RdiiNodeIndex[n_]].ID, (double)RdiiNodeFlow[n_]);\n"
            "              fprintf(RDPROBE, \"\\n\"); }\n")
s = edit(s, "        initUnitHydData();\n",
            "        initUnitHydData();\n"
            "        if (RDPROBE) { int j0 = RdiiNodeIndex[0]; fprintf(RDPROBE, \"P %d %d %ld %ld %a %a %a %a %a %d\\n\",\n"
            "            UHGroup[0].rainInterval, RdiiStep, UnitHyd[0].tPeak[0][0], UnitHyd[0].tBase[0][0], UnitHyd[0].r[0][0],\n"
            "            Node[j0].rdiiInflow->area / UCF(RAINFALL), UnitHyd[0].iaMax[0][0], UnitHyd[0].iaRecov[0][0],\n"
            "            UnitHyd[0].iaInit[0][0], Gage[UnitHyd[0].rainGage].rainInterval); }\n")
s = edit(s, "        report_writeRdiiStats(TotalRainVol, TotalRdiiVol);\n",
            "        report_writeRdiiStats(TotalRainVol, TotalRdiiVol);\n"
            "        if (RDPROBE) fprintf(RDPROBE, \"T %a %a %d %d\\n\", TotalRainVol, TotalRdiiVol, RdiiStep, UHGroup[0].rainInterval);\n")
open(os.path.join(out, "rdii_p.c"), "w").write(s)
# rdii_m.c - finding 23's fix: tag each rain interval with the month it fell in
s = edit(s, "                UHGroup[j].uh[k].pastMonth[i] = (char)month;\n",
            "                UHGroup[j].uh[k].pastMonth[i] = (char)(datetime_monthOfYear(gageDate) - 1);\n")
open(os.path.join(out, "rdii_m.c"), "w").write(s)
