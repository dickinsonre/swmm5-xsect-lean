#!/usr/bin/env python3
"""Rebuild the 'How many findings are fixed on the EPA GitHub?' tables in
docs/findings/findings.js from engine/upstream/findings_by_branch.tsv.
Findings 3 and 5 are set by hand to 'present' on every branch except owa_develop, and finding 39 on bug_fixes and perf_imprv
(their quoted lines carry added comments, and bug_fixes renames j in dwflow.c;
the offending lines were checked with grep).
  python3 make_epafixed.py <usepa clone>"""
import json, os, re, subprocess, sys
clone = sys.argv[1]
repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
rows = [l.rstrip("\n").split("\t") for l in open(os.path.join(repo, "engine/upstream/findings_by_branch.tsv"))][1:]
tab = {(r[0], r[1]): r[2] for r in rows}
br = []
for r in rows:
    if r[0] not in br: br.append(r[0])
for b in br:
    if b != "owa_develop":
        tab[(b, "3")] = "present"; tab[(b, "5")] = "present"
# bug_fixes and perf_imprv (same commit) exempt only storage units with
# sumdqdh == 0 from the surcharge branch (dynwave.c 685), so a junction drained
# only by outlets still freezes there: finding 39 is present (checked by hand).
for b in ("bug_fixes", "perf_imprv"):
    if (b, "39") in tab and tab[(b, "39")] == "changed": tab[(b, "39")] = "present"
D = json.loads(subprocess.run(["node", "-e", "const D=require(process.argv[1]);console.log(JSON.stringify(D.findings.map(f=>({n:f.n,t:f.title}))))",
                               os.path.join(repo, "docs/findings/findings.js")], capture_output=True, text=True).stdout)
titles = {str(f["n"]): f["t"] for f in D}
N = len(D)
keys = [str(n) for n in range(1, N + 1)]
dates = {b: subprocess.run(["git", "-C", clone, "log", "-1", "--format=%cs", "origin/" + b],
                           capture_output=True, text=True).stdout.strip() for b in br}
def short(t):
    t = t.split(",")[0]
    return t if len(t) <= 78 else t[:75].rsplit(" ", 1)[0] + "…"
brrows = []
for b in br:
    P = sum(tab[(b, k)] == "present" for k in keys)
    F = [k for k in keys if tab[(b, k)] == "fixed"]
    C = [k for k in keys if tab[(b, k)] == "changed"]
    brrows.append([b, dates[b], str(P), f"{len(F)} (finding {', '.join(F)})" if F else "0",
                   (", ".join(C) + (" (code predates them)" if b == "owa_develop" else " (checked by hand)")) if C else "0"])
code_br = [b for b in br if b != "owa_develop"]
name = {"present": "Present", "fixed": "Fixed", "changed": "Not comparable"}
frows = []
for k in keys:
    fixed_on = [b for b in code_br if tab[(b, k)] == "fixed"]
    frows.append([k, short(titles[k]), name[tab[("master", k)]], name[tab[("develop", k)]],
                  name[tab[("bug_fixes", k)]], ", ".join(fixed_on) if fixed_on else "none"])
p = os.path.join(repo, "docs/findings/findings.js")
s = open(p).read()
i = s.index("  epafixed: {"); j = s.index("  series: {")
sec = json.loads(subprocess.run(["node", "-e", "const D=require(process.argv[1]);console.log(JSON.stringify(D.epafixed))", p],
                                capture_output=True, text=True).stdout)
sec["branchHead"][2] = f"Findings present (of {N})"
sec["branchHead"][3] = f"Fixed (of {N})"
sec["branchRows"] = brrows
sec["rows"] = frows
present_all = sum(1 for k in keys if all(tab[(b, k)] == "present" for b in ["master", "develop"]))
nfixed_any = [k for k in keys if any(tab[(b, k)] == "fixed" for b in code_br)]
sec["intro"][0] = re.sub(r"How many of the \d+ findings", f"How many of the {N} findings", sec["intro"][0])
sec["intro"][1] = re.sub(r"^Count: \d+ of the \d+ findings", f"Count: {N - len(nfixed_any)} of the {N} findings", sec["intro"][1])
sec["intro"][1] = re.sub(r"None of findings 1 to 34 or 36 to \d+", f"None of findings 1 to 34 or 36 to {N}", sec["intro"][1])
s = s[:i] + "  epafixed: " + json.dumps(sec, ensure_ascii=False, indent=4).replace("\n", "\n  ") + ",\n\n\n" + s[j:]
open(p, "w").write(s)
print(f"{N} findings; present on master and develop: {present_all}; fixed on some branch: {nfixed_any}")
