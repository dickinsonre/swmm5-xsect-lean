// Minimal SWMM5 runner for WASI: swmm <inp> <rpt> <out>; prints the error code and mass balance errors.
#include <stdio.h>
#include "swmm5.h"
int main(int argc, char** argv)
{
    float r, f, q;
    int err;
    if (argc < 4) { printf("usage: swmm <inp> <rpt> <out>\n"); return 1; }
    err = swmm_run(argv[1], argv[2], argv[3]);
    swmm_getMassBalErr(&r, &f, &q);
    printf("SWMM %d error %d runoff %.3f routing %.3f quality %.3f\n", swmm_getVersion(), err, r, f, q);
    return err;
}
