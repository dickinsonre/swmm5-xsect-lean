# Copy of lidproc.c (EPA SWMM v5.2.4):
#   lidproc_s.c - finding 33's test fix: after modpuls_solve, a vegetative
#                 swale's surface outflow is set to what closes its water
#                 balance over the step (inflow - evap - infiltration + drop in
#                 stored volume, per unit area, not below 0). Stock returns the
#                 Manning outflow of the last flux evaluation, which need not
#                 match the storage change the solver settled on: at a 30-min
#                 step a full swale reports 2,316 in/h while holding 3 in.
#   python3 patch_swale.py <swmm>/src/solver <outdir>
import sys, os
src, out = sys.argv[1], sys.argv[2]
s = open(os.path.join(src, "lidproc.c")).read()
a = """    //... update moisture levels and flux rates over the time step
    i = modpuls_solve(MAX_LAYERS, x, xOld, xPrev, xMin, xMax, xTol,
                     fOld, f, tStep, omega, fluxRates);
"""
b = """    //... (test fix) stored swale volume at the start of the step
    double swaleV0 = 0.0, fTmp[MAX_LAYERS];
    if ( theLidProc->lidType == VEG_SWALE )
    {   swaleFluxRates(x, fTmp); swaleV0 = SurfaceVolume; }

    //... update moisture levels and flux rates over the time step
    i = modpuls_solve(MAX_LAYERS, x, xOld, xPrev, xMin, xMax, xTol,
                     fOld, f, tStep, omega, fluxRates);

    //... (test fix) keep the swale's outflow within its water balance
    if ( theLidProc->lidType == VEG_SWALE )
    {
        double qMax;
        swaleFluxRates(x, fTmp);
        qMax = SurfaceInflow - SurfaceEvap - StorageExfil + (swaleV0 - SurfaceVolume) / tStep;
        SurfaceOutflow = MAX(qMax, 0.0);
        //... water above the rim is already in this outflow
        x[SURF] = MIN(x[SURF], theLidProc->surface.thickness);
    }
"""
assert s.count(a) == 1
s = s.replace(a, b)
open(os.path.join(out, "lidproc_s.c"), "w").write(s)
