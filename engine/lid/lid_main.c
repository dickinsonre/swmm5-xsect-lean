// Runs a model (LID checks).
#include <stdio.h>
#include "swmm5.h"

int main(int argc, char** argv)
{
    double t = 0;

    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end(); swmm_close();

    return 0;
}
