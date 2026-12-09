// Runs a model, optionally recording every grnampt_getInfil call, and prints
// the infiltration and seepage totals from the mass balance.
#include <stdio.h>
#include "swmm5.h"
extern FILE* GAPROBE;
int main(int argc, char** argv)
{
    double t = 0;
    if (argc > 4) GAPROBE = fopen(argv[4], "w");
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end(); swmm_close();
    if (GAPROBE) fclose(GAPROBE);
    return 0;
}
