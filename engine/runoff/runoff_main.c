// Runs a model; prints the double-counted loss volume (finding 8) and, if a
// probe file is given, records curve number calls.
#include <stdio.h>
#include "swmm5.h"
extern double XS_VOL; extern long XS_N;
#ifdef CN
extern FILE* CNPROBE;
#endif
int main(int argc, char** argv)
{
    double t = 0;
#ifdef CN
    if (argc > 4) CNPROBE = fopen(argv[4], "w");
#endif
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end(); swmm_close();
    printf("steps with losses booked beyond the water available: %ld, excess volume %.6f m3\n", XS_N, XS_VOL * 0.0283168466);
    return 0;
}
