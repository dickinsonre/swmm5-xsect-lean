// Runs a pump deck and checks the wet well's water balance at every routing
// step: what entered (conduit C0), what left (every link out of WW), what
// flooded and the change in stored volume. Prints totals in m3 and the overdraw count: steps
// where the links leaving WW took more than inflow + stored volume / dt.
#include <stdio.h>
#include <math.h>
#include "headers.h"
#include "swmm5.h"
extern TRoutingTotals FlowTotals;
int main(int argc, char** argv)
{
    double t = 0, qfl, qflOld = 0, vfl = 0, dt, vin = 0, vout = 0, v0, vold, qin, qout, qinOld = 0, qoutOld = 0, worst = 0, err;
    const double M3 = 0.0283168466; int ww, i, over = 0, steps = 0;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    ww = project_findObject(NODE, "WW");
    swmm_start(0);
    v0 = vold = Node[ww].newVolume;
    do {
        if (swmm_step(&t)) break;
        if (t <= 0) break;
        dt = NewRoutingTime - OldRoutingTime; dt /= 1000.0;
        qin = 0; qout = 0;
        for (i = 0; i < Nobjects[LINK]; i++) {
            if (Link[i].node2 == ww && Link[i].newFlow > 0) qin += Link[i].newFlow;
            if (Link[i].node1 == ww && Link[i].newFlow > 0) qout += Link[i].newFlow;
        }
        qfl = Node[ww].overflow;
        if (qout > qin + vold / dt + 1e-9) over++;
        vfl += 0.5 * (qfl + qflOld) * dt; qflOld = qfl;
        vin += 0.5 * (qin + qinOld) * dt; vout += 0.5 * (qout + qoutOld) * dt;
        qinOld = qin; qoutOld = qout; vold = Node[ww].newVolume; steps++;
    } while (t > 0);
    err = vin - vout - vfl - (Node[ww].newVolume - v0);
    swmm_end(); 
    printf("steps %d, overdraw steps %d; in %.3f m3, out %.3f m3, flooded %.3f m3, storage change %.3f m3, imbalance %.3f m3; routing continuity %.3f %%\n",
        steps, over, vin * M3, vout * M3, vfl * M3, (Node[ww].newVolume - v0) * M3, err * M3, FlowTotals.pctError);
    swmm_close();
    return 0;
}
