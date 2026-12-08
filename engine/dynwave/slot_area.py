# 1) The slot area formula (dwflow.c 575-590, 618-619) in double precision.
# 2) In a slot run, full-conduit calls recorded by the probe: aMid against yMid/yFull.
#   python3 slot_area.py [probe.txt]
import math, sys
def w(x):
    if x < 0.985257: return 0.0
    if x > 1.78: return 0.01
    return 0.5423 * math.exp(-x ** 2.4)
print("exp(-1.3^2.4) = %.15f  (theorem assumes >= 0.15)" % math.exp(-1.3 ** 2.4))
print("exp(-1.7^2.4) = %.15f  (theorem assumes <= 0.03)" % math.exp(-1.7 ** 2.4))
xs = [1 + i / 10000 for i in range(30001)]
ext = [(x - 1) * w(x) for x in xs]
falls = [xs[i] for i in range(1, len(xs)) if ext[i] < ext[i - 1]]
print("slot area above crown falls with depth for y/yFull in [%.4f, %.4f]" % (falls[0], falls[-1]))
peak = max(ext[:8000]); back = next(x for x, e in zip(xs, ext) if x > 1.78 and e >= peak)
print("peak %.5f wMax*yFull at y/yFull = %.4f; area regained only at y/yFull = %.4f" % (peak, xs[ext.index(peak)], back))
if len(sys.argv) > 1:
    pts = []
    for line in open(sys.argv[1]):
        f = line.split()
        if f[0] != "M": continue
        yFull, aMid, yMid = float.fromhex(f[11]), float.fromhex(f[14]), float.fromhex(f[38])
        if int(f[19]) and yMid >= yFull: pts.append((yMid / yFull, aMid, f[3]))
    print("engine, slot run: %d sampled calls with yMid >= yFull (closed conduits)" % len(pts))
    if pts:
        hi = [p for p in pts if p[0] >= 1.29]
        print("  of these %d at yMid/yFull >= 1.29; highest yMid/yFull %.3f" % (len(hi), max(p[0] for p in pts)))
