#include <stdio.h>
#include "swmm5.h"
extern FILE* PROBE;
int main(int argc, char** argv)
{
    double t = 0; int err;
    PROBE = fopen(argv[4], "w");
    if ((err = swmm_open(argv[1], argv[2], argv[3]))) { printf("open error %d\n", err); return 1; }
    swmm_start(0);
    do { err = swmm_step(&t); } while (t > 0 && !err);
    swmm_end(); swmm_close(); fclose(PROBE);
    return 0;
}
