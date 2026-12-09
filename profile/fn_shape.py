#!/usr/bin/env python3
"""Structural facts about compiled functions (x86-64, gcc -O3): size, calls, indirect jumps (jump tables),
floating-point instructions. Usage: python3 -I fn_shape.py <binary> <func> [func ...]"""
import sys, subprocess, re
binary, want = sys.argv[1], sys.argv[2:]
dis = subprocess.run(["objdump", "-d", "--no-show-raw-insn", binary], capture_output=True, text=True).stdout
cur, body = None, {}
for ln in dis.splitlines():
    m = re.match(r"^[0-9a-f]+ <(.+)>:$", ln)
    if m:
        cur = m.group(1); body.setdefault(cur, []); continue
    if cur and re.match(r"^\s+[0-9a-f]+:\s+\S", ln):
        body[cur].append(ln.split(":", 1)[1].strip())
print(f"{'function':28s} {'insns':>6s} {'calls':>6s} {'callees':>8s} {'ind.jmp':>8s} {'FP insns':>9s} {'div/sqrt':>9s}")
for f in want:
    b = body.get(f)
    if not b:
        print(f"{f:28s} not found as a compiled symbol (inlined)"); continue
    calls = [x for x in b if x.startswith("call")]
    callees = sorted({re.sub(r".*<(.+?)(\+0x[0-9a-f]+)?>.*", r"\1", x) for x in calls if "<" in x})
    ind = [x for x in b if re.match(r"(notrack )?jmp\s+\*", x)]
    fp = [x for x in b if "%xmm" in x or "%ymm" in x]
    dv = [x for x in b if re.match(r"v?(div|sqrt)[sp]d", x)]
    print(f"{f:28s} {len(b):6d} {len(calls):6d} {len(callees):8d} {len(ind):8d} {len(fp):9d} {len(dv):9d}   {', '.join(callees[:9])}")
