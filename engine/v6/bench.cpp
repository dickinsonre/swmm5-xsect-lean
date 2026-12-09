// Per-call microbenchmark of the three table lookups (NOT whole-run time).
// Interleaved A/B/C, repeated; reports median ns per call and the spread.
#include <chrono>
#include <cstdio>
#include <random>
#include <vector>
#include <algorithm>
#include <cmath>
#include "XSectLookup.hpp"
#include "xsect_tables.hpp"
#include "lookup_local.hpp"
using namespace openswmm;
using clk = std::chrono::steady_clock;
static const int M = 1 << 15;      // 32k doubles = 256 KB, stays in cache
static const int PASSES = 400;
template <class F> static double thr(F f, const std::vector<double>& xs, double& sink) {  // independent calls
    auto t0 = clk::now(); double s = 0;
    for (int p = 0; p < PASSES; ++p) for (int k = 0; k < M; ++k) s += f(xs[k]);
    auto t1 = clk::now(); sink += s;
    return std::chrono::duration<double, std::nano>(t1 - t0).count() / (double(PASSES) * M);
}
template <class F> static double lat(F f, double& sink) {  // each call's input depends on the last output
    auto t0 = clk::now(); double x = 0.37, s = 0;
    const long n = long(PASSES) * M / 4;
    for (long k = 0; k < n; ++k) { double y = f(x); s += y; x = 0.25 + 0.5 * y * 0.7; }
    auto t1 = clk::now(); sink += s;
    return std::chrono::duration<double, std::nano>(t1 - t0).count() / double(n);
}
int main(int argc, char** argv) {
    int reps = argc > 1 ? atoi(argv[1]) : 9;
    volatile int vn = xsect_tables::N_A_Circ;   // table size hidden from the compiler for the "runtime n" case
    std::mt19937_64 rng(7); std::uniform_real_distribution<double> U(0.0, 1.0);
    std::vector<double> xs(M); for (double& x : xs) x = U(rng);
    const double* T = xsect_tables::A_Circ; const int NC = xsect_tables::N_A_Circ;
    double sink = 0;
    struct R { std::vector<double> v; };
    R r[12];
    for (int rep = 0; rep < reps + 1; ++rep) {     // first rep is warm-up, discarded
        int n = vn;
        double a[12] = {
          thr([&](double x){ return xsect::lookup_exact(x, T, NC); }, xs, sink),
          thr([&](double x){ return xsect::lookup_fast(x, T, NC); }, xs, sink),
          thr([&](double x){ return swmmbob::lookup_local(x, T, NC); }, xs, sink),
          thr([&](double x){ return xsect::lookup_exact(x, T, n); }, xs, sink),
          thr([&](double x){ return xsect::lookup_fast(x, T, n); }, xs, sink),
          thr([&](double x){ return swmmbob::lookup_local(x, T, n); }, xs, sink),
          lat([&](double x){ return xsect::lookup_exact(x, T, NC); }, sink),
          lat([&](double x){ return xsect::lookup_fast(x, T, NC); }, sink),
          lat([&](double x){ return swmmbob::lookup_local(x, T, NC); }, sink),
          lat([&](double x){ return xsect::lookup_exact(x, T, n); }, sink),
          lat([&](double x){ return xsect::lookup_fast(x, T, n); }, sink),
          lat([&](double x){ return swmmbob::lookup_local(x, T, n); }, sink)};
        if (rep) for (int k = 0; k < 12; ++k) r[k].v.push_back(a[k]);
    }
    const char* nm[12] = {"independent calls, n const: exact", "fast", "local", "independent calls, n runtime: exact", "fast", "local",
                          "dependent chain,  n const: exact", "fast", "local", "dependent chain,  n runtime: exact", "fast", "local"};
    for (int g = 0; g < 4; ++g) {
        double med[3];
        for (int k = 0; k < 3; ++k) { auto& v = r[3*g+k].v; std::sort(v.begin(), v.end()); med[k] = v[v.size()/2];
            std::printf("%-36s median %6.2f ns  (min %6.2f  max %6.2f, %d reps)\n", nm[3*g+k], med[k], v.front(), v.back(), (int)v.size()); }
        // per-rep ratio range
        std::printf("    exact/fast = %.2fx   exact/local = %.2fx   fast/local = %.2fx\n", med[0]/med[1], med[0]/med[2], med[1]/med[2]);
    }
    std::fprintf(stderr, "sink %g\n", sink);
}
