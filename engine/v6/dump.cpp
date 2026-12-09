// Dump x and the three lookups (hex floats) for an exact-arithmetic error check.
#include <cstdio>
#include <random>
#include <cmath>
#include "XSectLookup.hpp"
#include "xsect_tables.hpp"
#include "lookup_local.hpp"
using namespace openswmm;
struct Tab { const char* name; const double* t; int n; };
#define T(x) {#x, xsect_tables::x, xsect_tables::N_##x}
static const Tab tabs[] = {T(A_Circ), T(R_Circ), T(W_Circ), T(S_Circ), T(Y_Circ), T(S_Egg), T(W_Gothic), T(A_Arch), T(R_HorizEllipse)};
int main() {
    std::mt19937_64 rng(2030);
    std::uniform_real_distribution<double> U(0.0, 1.0);
    for (const Tab& tb : tabs) {
        for (int j = 0; j < 6000; ++j) {
            double x = (j < 4000) ? U(rng) : (j < 5000 ? U(rng) * 2.0 / (tb.n - 1) : 1.0 - U(rng) * 2.0 / (tb.n - 1));
            std::printf("%s %a %a %a %a\n", tb.name, x, xsect::lookup_exact(x, tb.t, tb.n), xsect::lookup_fast(x, tb.t, tb.n), swmmbob::lookup_local(x, tb.t, tb.n));
        }
    }
}
