# Copy of snow.c (EPA SWMM v5.2.4):
#   snow_p.c - records the inputs and outputs of every reduceColdContent and
#              routeSnowmelt call
#   python3 patch_snow.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "snow.c")).read()
def edit(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
s = edit(s, "#include \"headers.h\"\n", "#include \"headers.h\"\n#include <stdio.h>\nFILE* SNPROBE = NULL;\n")
s = edit(s, "double reduceColdContent(TSnowpack* snowpack, int i, double smelt, double ccFactor)\n//",
 "static double reduceColdContent_o(TSnowpack* snowpack, int i, double smelt, double ccFactor);\n"
 "double reduceColdContent(TSnowpack* snowpack, int i, double smelt, double ccFactor)\n"
 "{ double cc = snowpack->coldc[i]; double r = reduceColdContent_o(snowpack, i, smelt, ccFactor);\n"
 "  if (SNPROBE) fprintf(SNPROBE, \"C %a %a %a %a %a\\n\", cc, smelt, ccFactor, r, snowpack->coldc[i]); return r; }\n"
 "static double reduceColdContent_o(TSnowpack* snowpack, int i, double smelt, double ccFactor)\n//")
s = edit(s, "double routeSnowmelt(TSnowpack* snowpack, int i, double smelt, double asc,\n                     double rainfall, double tStep)\n//",
 "static double routeSnowmelt_o(TSnowpack* snowpack, int i, double smelt, double asc, double rainfall, double tStep);\n"
 "double routeSnowmelt(TSnowpack* snowpack, int i, double smelt, double asc,\n                     double rainfall, double tStep)\n"
 "{ double w = snowpack->wsnow[i], f = snowpack->fw[i]; double r = routeSnowmelt_o(snowpack, i, smelt, asc, rainfall, tStep);\n"
 "  if (SNPROBE) fprintf(SNPROBE, \"R %a %a %a %a %a %a %a %a %a %a\\n\", Snowmelt[snowpack->snowmeltIndex].fwfrac[i], w, f, smelt, asc, rainfall, tStep,\n"
 "      r, snowpack->wsnow[i], snowpack->fw[i]); return r; }\n"
 "static double routeSnowmelt_o(TSnowpack* snowpack, int i, double smelt, double asc,\n                     double rainfall, double tStep)\n//")
open(os.path.join(out, "snow_p.c"), "w").write(s)

# snow_f.c - finding 29's fix: snow plowed to another subcatchment is moved
#            as a volume. Stock scales the depth by the ratio of the two
#            area fractions only, as if both subcatchments had the same area,
#            so plowing from a small subcatchment to a large one makes snow.
f = open(os.path.join(src, "snow.c")).read()
a = "                    f = snowpack->fArea[SNOW_PLOWABLE] / f;\n"
assert f.count(a) == 1
f = f.replace(a, "                    f = snowpack->fArea[SNOW_PLOWABLE] * (Subcatch[j].area - Subcatch[j].lidArea)\n"
                 "                        / (f * (Subcatch[m].area - Subcatch[m].lidArea));\n")
open(os.path.join(out, "snow_f.c"), "w").write(f)
