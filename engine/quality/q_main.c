// Runs a model, recording getMixedQual / getReactedQual calls if a probe file is given.
#include <stdio.h>
#include "swmm5.h"
extern FILE* QPROBE;
int main(int argc, char** argv)
{
    double t = 0;
    if (argc > 4) QPROBE = fopen(argv[4], "w");
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end(); swmm_close();
    if (QPROBE) fclose(QPROBE);
    return 0;
}
