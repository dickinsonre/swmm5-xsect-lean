#!/usr/bin/env python3
"""Is each finding still in the USEPA code, branch by branch?

  python3 findings_check.py <usepa clone> <out.tsv>

For a finding with a test patch (patches/NN-fNN_*.patch), the branch's solver
source is extracted and the patch dry-run: if it applies forward, the offending
code is unchanged ("present"); if it applies in reverse, the branch already has
the fix ("fixed"); otherwise "changed" (the code moved or was rewritten; checked
by hand). A finding without a patch is checked by the lines of offending code
quoted in docs/findings/findings.js: "present" if every quoted line is in the
branch (whitespace ignored), otherwise "changed".
"""
import os, re, subprocess, sys, tempfile, json, glob

clone, out = sys.argv[1], sys.argv[2]
repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BRANCHES = ["master", "develop", "bug_fixes", "perf_imprv", "dev-elliptical_pipes",
            "dev-seasonal-cninfil", "dev-flow_format", "dev-constants",
            "dev-output-buffer", "dev-report_warning", "dev-swmm-api",
            "inlet_improvement", "owa_develop"]

findings = json.loads(subprocess.run(
    ["node", "-e", "const D=require(process.argv[1]); console.log(JSON.stringify(D.findings.map(f=>({n:f.n,code:f.code||''}))))",
     os.path.join(repo, "docs/findings/findings.js")], capture_output=True, text=True).stdout)

patches = {}
for p in sorted(glob.glob(os.path.join(repo, "patches", "*.patch")) +
                glob.glob(os.path.join(repo, "patches", "experimental", "*.patch"))):
    m = re.match(r"\d+-([fi])(\d+)b?_", os.path.basename(p))
    if m:
        key = ("#" if m.group(1) == "i" else "") + str(int(m.group(2)))
        patches.setdefault(key, []).append(p)

def extract(branch):
    d = tempfile.mkdtemp(prefix="up_")
    tar = subprocess.run(["git", "-C", clone, "archive", "origin/" + branch, "src"],
                         capture_output=True)
    subprocess.run(["tar", "-x", "-C", d], input=tar.stdout)
    solver = None
    for root, _, files in os.walk(d):
        if "dynwave.c" in files:
            solver = root; break
    return d, solver

def patch_state(base, solver, p):
    # patches are written for a/src/solver/...; make the tree look like that
    work = tempfile.mkdtemp(prefix="pw_")
    os.makedirs(os.path.join(work, "src"))
    subprocess.run(["cp", "-r", solver, os.path.join(work, "src", "solver")])
    def ok(*args):
        return subprocess.run(["patch", "-p1", "--dry-run", "-s", "-f", *args, "-i", p],
                              cwd=work, capture_output=True).returncode == 0
    st = "present" if ok() else ("fixed" if ok("-R") else "changed")
    subprocess.run(["rm", "-rf", work])
    return st

def norm(s): return re.sub(r"\s+", "", s)

def sig_lines(code):
    keep = []
    for l in code.split("\n"):
        t = l.strip()
        if not t or t.startswith("/*") or t.startswith("//") or t.startswith("...") or t == "{" or t == "}":
            continue
        if len(norm(t)) < 12: continue
        keep.append(norm(t))
    return keep

rows = []
for b in BRANCHES:
    d, solver = extract(b)
    if solver is None:
        rows.append((b, "-", "no solver source")); continue
    text = ""
    for f in glob.glob(os.path.join(solver, "*.c")) + glob.glob(os.path.join(solver, "*.dat")):
        text += norm(open(f, errors="replace").read())
    for f in findings:
        key = str(f["n"])
        if key in patches:
            states = [patch_state(d, solver, p) for p in patches[key]]
            st = "fixed" if "fixed" in states else ("present" if all(s == "present" for s in states) else
                 "present" if "present" in states else "changed")
            how = "patch"
        else:
            lines = sig_lines(f["code"])
            if not lines:
                st, how = "no code quoted", "-"
            else:
                found = sum(1 for l in lines if l in text)
                st = "present" if found == len(lines) else "changed"
                how = f"quoted lines {found}/{len(lines)}"
        rows.append((b, key, st, how))
    for key in ("#140", "#242"):
        states = [patch_state(d, solver, p) for p in patches.get(key, [])]
        st = "fixed" if "fixed" in states else ("present" if "present" in states else "changed")
        rows.append((b, key, st, "patch"))
    subprocess.run(["rm", "-rf", d])

with open(out, "w") as f:
    f.write("branch\tfinding\tstate\thow\n")
    for r in rows: f.write("\t".join(r) + "\n")
print("wrote", out, len(rows))
