# Runs every rdii3_model case through the RDII probe engine and prints the
# three volumes side by side, with the independently integrated RTK volume.
#   python3 rdii3_check.py <dir holding the engine> [engine name, default rd]
import sys, os, subprocess, re
B = sys.argv[1]; ENG = sys.argv[2] if len(sys.argv) > 2 else "rd"; here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import rdii3_model as m
M3 = 0.0283168466
print(f"{'case':13s} {'gage rain':>10s} {'rain booked':>12s} {'RTK by hand':>12s} {'RDII made':>10s} {'RDII routed':>12s}  made/hand  report ratio vs sum R")
for case in m.CASES:
    gage, expect = m.make(f"{B}/r3.inp", case)
    out = subprocess.run([f"{B}/{ENG}", f"{B}/r3.inp", f"{B}/r3.rpt", f"{B}/r3.out", f"{B}/r3.txt"], capture_output=True, text=True).stdout
    routed = float(re.search(r"RDII inflow ([\d.]+)", out).group(1))
    t = [l.split() for l in open(f"{B}/r3.txt") if l.startswith("T ")][0]
    booked, made = float.fromhex(t[1]) * M3, float.fromhex(t[2]) * M3
    ratio = re.search(r"RDII Ratio \.+\s+([\d.]+)", open(f"{B}/r3.rpt", errors="ignore").read()).group(1)
    sets = m.CASES[case][2]; sumR = " / ".join(f"{sum(r for r, _, _ in v):.3f}" for v in sets.values())
    err = [l for l in open(f"{B}/r3.rpt", errors="ignore") if "ERROR" in l]
    print(f"{case:13s} {gage:10.2f} {booked:12.2f} {expect:12.2f} {made:10.2f} {routed:12.2f}  {made/expect:9.4f}  {ratio} vs {sumR} {err[0].strip() if err else ''}")
