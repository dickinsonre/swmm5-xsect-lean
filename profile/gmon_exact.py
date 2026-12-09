#!/usr/bin/env python3
"""Exact sample counts from a gmon.out PC histogram (no gprof rounding).
Usage: python3 -I gmon_exact.py <binary> <gmon.out> <out.tsv>
Writes one row per sampled address bin: count, address, compiled symbol, source function (innermost,
inlining resolved by addr2line -i), file, line."""
import sys, struct, subprocess, bisect, os

binary, gmon, out = sys.argv[1:4]
b = open(gmon, "rb").read()
assert b[:4] == b"gmon", "not a gmon file"
pos = 4 + 4 + 12
bins = {}
rate = None
while pos < len(b):
    tag = b[pos]; pos += 1
    if tag == 0:  # histogram record
        low, high, n, r = struct.unpack_from("<QQII", b, pos); pos += 24
        pos += 15 + 1
        rate = r
        cnt = struct.unpack_from(f"<{n}H", b, pos); pos += 2 * n
        step = (high - low) / n
        for i, c in enumerate(cnt):
            if c:
                a = low + int(i * step)
                bins[a] = bins.get(a, 0) + c
    elif tag == 1:  # call-graph arc
        pos += 8 + 8 + 4
    elif tag == 2:  # basic-block counts
        (k,) = struct.unpack_from("<I", b, pos); pos += 4 + k * 16
    else:
        raise SystemExit(f"unknown gmon tag {tag} at {pos}")

# compiled symbols (text) from nm, sorted by address
syms = []
for ln in subprocess.run(["nm", "-n", "--defined-only", binary], capture_output=True, text=True).stdout.splitlines():
    p = ln.split()
    if len(p) == 3 and p[1] in "TtWwiI":
        syms.append((int(p[0], 16), p[2]))
syms.sort()
saddr = [s[0] for s in syms]


def sym_of(a):
    i = bisect.bisect_right(saddr, a) - 1
    return syms[i][1] if i >= 0 else "?"


addrs = sorted(bins)
res = subprocess.run(["addr2line", "-e", binary, "-f", "-i", "-a"], input="\n".join(hex(a) for a in addrs),
                     capture_output=True, text=True).stdout.splitlines()
# output: for each address: "0xADDR" line, then (function, file:line) pairs, innermost first
info, cur, k = {}, None, 0
i = 0
while i < len(res):
    ln = res[i]
    if ln.startswith("0x"):
        cur = int(ln, 16)
        fn, fl = res[i + 1], res[i + 2]
        f, _, l = fl.rpartition(":")
        l = l.split()[0]
        info[cur] = (fn, os.path.basename(f) if f not in ("??", "") else "", l if l.isdigit() else "0")
        i += 3
    else:
        i += 1
tot = sum(bins.values())
with open(out, "w") as w:
    w.write(f"#total_samples\t{tot}\trate_hz\t{rate}\n")
    for a in addrs:
        fn, f, l = info.get(a, ("?", "", "0"))
        cs = sym_of(a)
        if fn in ("??", "?"):
            fn = cs
        w.write(f"{bins[a]}\t{a:x}\t{cs}\t{fn}\t{f}\t{l}\n")
print(f"{os.path.basename(os.path.dirname(os.path.abspath(gmon)))}: {tot} samples at {rate} Hz = {tot / rate:.2f} s CPU")
