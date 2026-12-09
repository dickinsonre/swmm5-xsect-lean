// Deviation of lookup_fast / lookup_local from lookup_exact over every OpenSWMM 6 geometry table.
// Build: g++ -O2 -std=c++20 -fno-fast-math -ffp-contract=off -I<engine>/src/engine/hydraulics dev.cpp
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <random>
#include <vector>
#include <algorithm>
#include "XSectLookup.hpp"
#include "xsect_tables.hpp"
#include "lookup_local.hpp"
using namespace openswmm;
struct Tab { const char* name; const double* t; int n; };
#define T(x) {#x, xsect_tables::x, xsect_tables::N_##x}
static const Tab tabs[] = {
 T(A_Circ),T(R_Circ),T(Y_Circ),T(S_Circ),T(W_Circ),T(A_Egg),T(R_Egg),T(Y_Egg),T(S_Egg),T(W_Egg),
 T(A_Horseshoe),T(R_Horseshoe),T(Y_Horseshoe),T(S_Horseshoe),T(W_Horseshoe),T(Y_Gothic),T(S_Gothic),T(W_Gothic),
 T(Y_Catenary),T(S_Catenary),T(W_Catenary),T(Y_SemiEllip),T(S_SemiEllip),T(W_SemiEllip),
 T(A_Baskethandle),T(R_Baskethandle),T(Y_BasketHandle),T(S_BasketHandle),T(W_BasketHandle),
 T(Y_SemiCirc),T(S_SemiCirc),T(W_SemiCirc),T(A_HorizEllipse),T(R_HorizEllipse),T(W_HorizEllipse),
 T(A_VertEllipse),T(R_VertEllipse),T(W_VertEllipse),T(A_Arch),T(R_Arch),T(W_Arch)};
static int64_t ulps(double a, double b) {
    int64_t ia, ib; std::memcpy(&ia, &a, 8); std::memcpy(&ib, &b, 8);
    return ia > ib ? ia - ib : ib - ia; // both >= 0 here
}
struct Stat { double max_abs = 0, max_rel = 0, x_abs = 0, x_rel = 0; int64_t max_ulp = 0; long n = 0, identical = 0, idx_flip = 0; };
static void upd(Stat& s, double x, double e, double v, int n) {
    s.n++;
    if (std::memcmp(&e, &v, 8) == 0) { s.identical++; return; }
    double d = std::fabs(e - v);
    if (d > s.max_abs) { s.max_abs = d; s.x_abs = x; }
    if (std::fabs(e) > 0 && d / std::fabs(e) > s.max_rel) { s.max_rel = d / std::fabs(e); s.x_rel = x; }
    s.max_ulp = std::max(s.max_ulp, ulps(e, v));
    (void)n;
}
int main() {
    std::mt19937_64 rng(1729);
    std::uniform_real_distribution<double> U(0.0, 1.0);
    Stat allF, allL; double worst_gate_F = 0, worst_gate_L = 0;
    std::printf("%-16s %3s | %-9s %-9s %-9s %7s %6s | %-9s %-9s %-9s %7s\n", "table", "n", "fast:abs", "rel", "@x(rel)", "ident%", "flips", "local:abs", "rel", "@x(rel)", "ident%");
    for (const Tab& tb : tabs) {
        std::vector<double> xs;
        const int N = tb.n - 1;
        for (int k = 0; k <= N; ++k) {               // every knot and its 16 neighbours each side
            double x = static_cast<double>(k) / N, lo = x, hi = x;
            xs.push_back(x);
            for (int j = 0; j < 16; ++j) { lo = std::nextafter(lo, -1.0); hi = std::nextafter(hi, 2.0); if (lo >= 0) xs.push_back(lo); if (hi <= 1.0) xs.push_back(hi); }
            double xr = k * (1.0 / N), a = xr, b = xr; // the knot as legacy computes it (i*delta)
            xs.push_back(xr);
            for (int j = 0; j < 16; ++j) { a = std::nextafter(a, -1.0); b = std::nextafter(b, 2.0); if (a >= 0) xs.push_back(a); if (b <= 1.0) xs.push_back(b); }
        }
        for (int j = 0; j < 2000000; ++j) xs.push_back(U(rng));                 // uniform
        for (int j = 0; j < 500000; ++j) xs.push_back(U(rng) * 2.0 / N);        // dense in the two quadratic segments
        for (int j = 0; j < 200000; ++j) xs.push_back(std::ldexp(U(rng), -(int)(rng() % 60)));  // tiny x down to 1e-18
        for (int j = 0; j < 200000; ++j) xs.push_back(1.0 - std::ldexp(U(rng), -(int)(rng() % 50))); // near full
        Stat F, L;
        for (double x : xs) {
            double e = xsect::lookup_exact(x, tb.t, tb.n), f = xsect::lookup_fast(x, tb.t, tb.n), l = swmmbob::lookup_local(x, tb.t, tb.n);
            upd(F, x, e, f, tb.n); upd(L, x, e, l, tb.n);
            int ie = static_cast<int>(x / (1.0 / N)), ifs = static_cast<int>(x * N);
            if (ie != ifs) F.idx_flip++;
            // the engine's own gate: Close(a,b) = |a-b| <= 1e-8 + 1e-7*|a|
            worst_gate_F = std::max(worst_gate_F, std::fabs(e - f) / (1e-8 + 1e-7 * std::fabs(e)));
            worst_gate_L = std::max(worst_gate_L, std::fabs(e - l) / (1e-8 + 1e-7 * std::fabs(e)));
        }
        std::printf("%-16s %3d | %.3e %.3e %.3e %6.2f%% %6ld | %.3e %.3e %.3e %6.2f%%\n", tb.name, tb.n, F.max_abs, F.max_rel, F.x_rel, 100.0 * F.identical / F.n, F.idx_flip, L.max_abs, L.max_rel, L.x_rel, 100.0 * L.identical / L.n);
        allF.max_abs = std::max(allF.max_abs, F.max_abs); allF.max_rel = std::max(allF.max_rel, F.max_rel); allF.n += F.n; allF.identical += F.identical; allF.idx_flip += F.idx_flip; allF.max_ulp = std::max(allF.max_ulp, F.max_ulp);
        allL.max_abs = std::max(allL.max_abs, L.max_abs); allL.max_rel = std::max(allL.max_rel, L.max_rel); allL.n += L.n; allL.identical += L.identical; allL.max_ulp = std::max(allL.max_ulp, L.max_ulp);
    }
    std::printf("\nALL 41 tables, %ld evaluations each variant\n", allF.n);
    std::printf("lookup_fast : max abs %.3e  max rel %.3e  bit-identical %.2f%%  index flips %ld  worst gate fraction %.3e\n", allF.max_abs, allF.max_rel, 100.0 * allF.identical / allF.n, allF.idx_flip, worst_gate_F);
    std::printf("lookup_local: max abs %.3e  max rel %.3e  bit-identical %.2f%%  worst gate fraction %.3e\n", allL.max_abs, allL.max_rel, 100.0 * allL.identical / allL.n, worst_gate_L);
    return 0;
}
