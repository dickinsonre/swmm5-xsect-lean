// Runs a model and splits the groundwater continuity residual (m3) between
// steps where gwater.c clamped the state after the ODE solve and steps where
// it did not.
#include <stdio.h>
#include "swmm5.h"
extern double GW_RES_CLAMP, GW_RES_FREE, GW_W0, GW_RES_CAP, GW_DEEP, GW_DEEP_OVER; extern long GW_N_CLAMP, GW_N, GW_N_CAP;
int main(int argc, char** argv)
{
    double t = 0; const double M3 = 0.0283168466;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(0);
    do { if (swmm_step(&t)) break; } while (t > 0);
    swmm_end(); swmm_close();
    printf("GW steps %ld (clamped %ld); booked minus stored: clamped steps %.3f m3, other steps %.3f m3; initial aquifer water %.1f m3\n",
        GW_N, GW_N_CLAMP, GW_RES_CLAMP * M3, GW_RES_FREE * M3, GW_W0 * M3);
    printf("   deep loss booked %.1f m3; steps with the deep-loss cap binding %ld, their residual %.3f m3, booked beyond lower-zone water on them %.3f m3\n",
        GW_DEEP * M3, GW_N_CAP, GW_RES_CAP * M3, GW_DEEP_OVER * M3);
    return 0;
}
