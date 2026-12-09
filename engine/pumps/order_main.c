// Prints, each routing step: step, WW depth, P1 flow, WW inflow, WW overflow, WW volume (ft, cfs, ft3).
#include "headers.h"
#include "swmm5.h"
int main(int c, char**v){ double t=0; int ww,p,n=0; swmm_open(v[1],v[2],v[3]); ww=project_findObject(NODE,"WW"); p=project_findObject(LINK,"P1"); swmm_start(0);
 do{ if(swmm_step(&t)||t<=0)break; n++; printf("%d %.9g %.9g %.9g %.9g %.9g\n",n,Node[ww].newDepth,Link[p].newFlow,Node[ww].inflow,Node[ww].overflow,Node[ww].newVolume);}while(t>0); swmm_end(); swmm_close(); return 0;}
