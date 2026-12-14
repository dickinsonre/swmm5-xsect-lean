// Finding 38 probe: opens a model, runs only SWMM's start-up, and prints the
// conduits' starting volume as stock books it and as dwflow_execute would book it.
//   start_probe <inp> <rpt> <out>  ->  "<links changed> <stock ft3> <dw ft3>"
#include <stdio.h>
#include "swmm5.h"
extern double StartProbeOld, StartProbeNew; extern int StartProbeLinks;
int main(int argc, char* argv[])
{
    if ( argc < 4 ) return 1;
    if ( swmm_open(argv[1], argv[2], argv[3]) == 0 && swmm_start(0) == 0 )
        printf("%d %.6f %.6f\n", StartProbeLinks, StartProbeOld, StartProbeNew);
    else printf("error\n");
    swmm_end(); swmm_close();
    return 0;
}
