// Water ledgers in m3 for findings 8 and 11: runs a model, then prints every
// term of massbal.c's runoff and groundwater balances and recomputes the
// percentage the report prints from them.
//   ledger <inp> <rpt> <out>
#include <stdio.h>
#include <math.h>
#include "swmm5.h"
#include "headers.h"
extern TRunoffTotals RunoffTotals; extern TGwaterTotals GwaterTotals;
double massbal_getGwaterError(void);
int main(int argc, char** argv)
{
    double t = 0; const double M3 = 0.0283168466;
    if (swmm_open(argv[1], argv[2], argv[3])) return 1;
    swmm_start(1);
    do { if (swmm_step(&t)) break; } while (t > 0);
    massbal_getRunoffError(); massbal_getGwaterError();
    {
    TRunoffTotals R = RunoffTotals; TGwaterTotals G = GwaterTotals;
    double rin = R.rainfall + R.runon + R.initStorage + R.initSnowCover;
    double rout = R.evap + R.infil + R.runoff + R.drains + R.snowRemoved + R.finalStorage + R.finalSnowCover;
    printf("RUNOFF  in:  rain %.3f  runon %.3f  initial storage %.3f  = %.3f m3\n",
        R.rainfall*M3, R.runon*M3, R.initStorage*M3, rin*M3);
    printf("RUNOFF  out: evaporation %.3f  infiltration %.3f  runoff %.3f  drains %.3f  final storage %.3f  = %.3f m3\n",
        R.evap*M3, R.infil*M3, R.runoff*M3, R.drains*M3, R.finalStorage*M3, rout*M3);
    printf("RUNOFF  in - out %.3f m3; 100 x (1 - out/in) = %.3f %%\n", (rin-rout)*M3, 100*(1-rout/rin));
    if (G.infil > 0 || G.initStorage > 0) {
    double gin = G.infil + G.initStorage;
    double gout = G.upperEvap + G.lowerEvap + G.lowerPerc + G.gwater + G.finalStorage;
    printf("GWATER  in:  infiltration %.3f  initial storage %.3f  = %.3f m3\n", G.infil*M3, G.initStorage*M3, gin*M3);
    printf("GWATER  out: upper evap %.3f  lower evap %.3f  deep loss %.3f  lateral flow %.3f  final storage %.3f  = %.3f m3\n",
        G.upperEvap*M3, G.lowerEvap*M3, G.lowerPerc*M3, G.gwater*M3, G.finalStorage*M3, gout*M3);
    printf("GWATER  in - out %.3f m3; 100 x (1 - out/in) = %.3f %%\n", (gin-gout)*M3, 100*(1-gout/gin)); }
    }
    swmm_end(); swmm_report(); swmm_close();
    return 0;
}
