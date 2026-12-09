// Finding 32 probe for OWA extran7_type3_high_pump_rate: dq/dh of the two
// conduits and the pump at discharge node 15009, and how often their sum is negative.
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int c, char** v){ double t=0; int a, b, p, k=0, neg=0;
 swmm_open(v[1],v[2],v[3]); a=project_findObject(LINK,"1570"); b=project_findObject(LINK,"8130"); p=project_findObject(LINK,"90010"); swmm_start(0);
 do { if(swmm_step(&t)||t<=0)break; k++; double s = Link[a].dqdh + Link[b].dqdh + Link[p].dqdh; if (s < 0) neg++;
   if (k==300) printf("step %d: dq/dh 1570 %.3f, 8130 %.3f, pump %.3f; sum at 15009 %.3f ft2/s\n", k, Link[a].dqdh, Link[b].dqdh, Link[p].dqdh, s);
 } while(t>0); printf("steps %d, sum of dq/dh at 15009 negative in %d\n", k, neg); swmm_end(); swmm_close(); return 0; }
