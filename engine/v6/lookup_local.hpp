// Candidate division-free geometry-table interpolation in local segment coordinates.
// Proposed 2026-12-08 for OpenSWMM 6 (not part of upstream). Same real-number function as
// openswmm::xsect::lookup_exact for x >= 0 (Lean: SwmmXsect.V6.lookupLocal_eq_exact).
// Not bit-identical to lookup_exact; see the measured deviation in the write-up.
#pragma once
namespace swmmbob {
inline double lookup_local(double x, const double* t, int n) noexcept {
    const double inv_delta = static_cast<double>(n - 1); // exact integer
    if (x < 0.0)
        x = 0.0;
    else if (x > 1.0)
        x = 1.0; // same pre-clamp as lookup_fast
    const double s = x * inv_delta; // position in table units
    const int i = static_cast<int>(s);
    if (i >= n - 1)
        return t[n - 1];
    const double f = s - static_cast<double>(i); // local coordinate in [0,1)
    double y = t[i] + f * (t[i + 1] - t[i]);
    if (i < 2) { // low-end quadratic, in the form q(f) = t_i + f d + f (f-1) c
        double y2 = y + f * (f - 1.0) * (t[i] / 2.0 - t[i + 1] + t[i + 2] / 2.0);
        if (y2 > 0.0)
            y = y2;
    }
    if (y < 0.0)
        y = 0.0;
    return y;
}
} // namespace swmmbob
