#include <stdio.h>
#include "swmm5.h"
extern long C_calls, C_wet, C_negdqdh, C_rwtd_nonpos; extern double C_mindenom, C_mindqdh;
extern long C_sur, C_negsum, C_negden, C_wrongway;
int main(int argc, char** argv)
{
    double t = 0; int err;
    if ((err = swmm_open(argv[1], argv[2], argv[3]))) { printf("open error %d\n", err); return 1; }
    swmm_start(0);
    do { err = swmm_step(&t); } while (t > 0 && !err);
    swmm_end(); swmm_close();
    printf("conduit calls %ld (wet %ld): dqdh < 0: %ld, min dqdh %.3e, min denom %.17g, rWtd <= 0: %ld\n",
           C_calls, C_wet, C_negdqdh, C_mindqdh, C_mindenom, C_rwtd_nonpos);
    printf("surcharged node updates %ld: sumdqdh < 0: %ld, denom < 0: %ld, moved against dQ: %ld\n",
           C_sur, C_negsum, C_negden, C_wrongway);
    return 0;
}
