# L/N probe records (hex floats) to exact integer ratios for check_li.lean.
#   python3 li_rat.py probe.txt probe.rat
import sys
with open(sys.argv[2], "w") as out:
    for line in open(sys.argv[1]):
        f = line.split(); r = [f[0]]
        for k, x in enumerate(f[1:], 1):
            if f[0] == "L" and k == 8: r += [x, "1"]
            else: n, d = float.fromhex(x).as_integer_ratio(); r += [str(n), str(d)]
        out.write(" ".join(r) + "\n")
