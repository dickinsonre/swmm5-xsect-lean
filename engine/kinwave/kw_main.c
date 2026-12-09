// Runs a KW deck: reports the Newton solve tally from kinwave_k.c, and at
// every step the divider node's inflow against the flows it sends on, and
// the diverted flow against the divider rule.
//   kw <inp> <rpt> <out>
#include <stdio.h>
#include <math.h>
#include "headers.h"
#include "swmm5.h"
extern long KW_N, KW_FAIL, KW_FULL, KW_ZERO, KW_EVALS, KW_MAXEV; extern double KW_MAXF;
extern TRoutingTotals FlowTotals;
int main(int argc, char** argv)
{
    double t = 0, worstBal = 0, worstRule = 0, vIn = 0, vDiv = 0; const double CMS = 0.0283168466;
    int d, i, steps = 0;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    d = project_findObject(NODE, "D1");
    swmm_start(1);
    do {
        double qIn, qOut = 0, qDiv = 0, rule = -1, f;
        if (swmm_step(&t)) break;
        if (t <= 0) break;
        steps++;
        if (d >= 0) {
            int k = Node[d].subIndex, dl = Divider[k].link;
            qIn = Node[d].inflow + Node[d].overflow;
            for (i = 0; i < Nobjects[LINK]; i++) if (Link[i].node1 == d) {
                double q = Conduit[Link[i].subIndex].q1 * Conduit[Link[i].subIndex].barrels;
                qOut += q; if (i == dl) qDiv = q; }
            if (fabs(qIn - qOut) > worstBal) worstBal = fabs(qIn - qOut);
            switch (Divider[k].type) {
              case CUTOFF_DIVIDER: rule = qIn <= Divider[k].qMin ? 0 : qIn - Divider[k].qMin; break;
              case WEIR_DIVIDER:
                if (qIn <= Divider[k].qMin) rule = 0;
                else { f = (qIn - Divider[k].qMin) / (Divider[k].qMax - Divider[k].qMin);
                       rule = f > 1 ? Divider[k].qMax * sqrt(f) : Divider[k].cWeir * pow(f * Divider[k].dhMax, 1.5) / UCF(FLOW); }
                break;
              default: rule = -1;
            }
            if (rule >= 0) { if (rule > qIn) rule = qIn; if (fabs(rule - qDiv) > worstRule) worstRule = fabs(rule - qDiv); }
            vIn += qIn; vDiv += qDiv;
        }
    } while (t > 0);
    swmm_end();
    printf("KW solves %ld: Newton %ld (mean %.2f, most %ld evaluations, largest |f| at the root %.2e), full %ld, zero %ld, failed %ld; routing continuity %.3f %%\n",
        KW_N, KW_N - KW_FAIL - KW_FULL - KW_ZERO, (double)KW_EVALS / (KW_N - KW_FAIL - KW_FULL - KW_ZERO + 1e-9), KW_MAXEV, KW_MAXF,
        KW_FULL, KW_ZERO, KW_FAIL, FlowTotals.pctError);
    if (d >= 0) printf("   divider: largest |inflow - outflows| %.2e m3/s; largest |diverted - rule| %.2e m3/s; diverted %.1f%% of inflow\n",
        worstBal * CMS, worstRule * CMS, 100 * vDiv / (vIn + 1e-30));
    swmm_close();
    return 0;
}
