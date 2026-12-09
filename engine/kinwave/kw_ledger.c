// Per-conduit water ledger (m3) under kinematic wave: inflow q1, outflow q2,
// change in stored volume, and what is left over.  ledger <inp> <rpt> <out>
#include <stdio.h>
#include "headers.h"
#include "swmm5.h"
int main(int c, char** v){ double t=0, dt, vi[20]={0}, vo[20]={0}, a0[20]; int i;
 swmm_open(v[1],v[2],v[3]); swmm_start(0);
 for(i=0;i<Nobjects[LINK];i++) a0[i]=Link[i].newVolume;
 do { if(swmm_step(&t)||t<=0)break; dt=(NewRoutingTime-OldRoutingTime)/1000.0;
   for(i=0;i<Nobjects[LINK];i++){ TConduit* k=&Conduit[Link[i].subIndex]; vi[i]+=k->q1*k->barrels*dt; vo[i]+=k->q2*k->barrels*dt; }
 } while(t>0);
 for(i=0;i<Nobjects[LINK];i++) printf("%s: in %.1f out %.1f stored %.1f, in - out - stored %.1f m3\n", Link[i].ID, vi[i]*0.0283168, vo[i]*0.0283168, (Link[i].newVolume-a0[i])*0.0283168, (vi[i]-vo[i]-(Link[i].newVolume-a0[i]))*0.0283168);
 swmm_end(); swmm_close(); return 0; }
