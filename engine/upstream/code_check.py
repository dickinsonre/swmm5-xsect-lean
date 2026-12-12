# For each finding (and each confirmed USEPA issue), check whether the offending
# code lines are still present, line for line, in each branch of the USEPA
# repository. Whitespace is ignored; comment-only and elision lines are skipped.
#   python3 code_check.py <usepa clone> <findings code json> <issue signatures json> <branch> ...
# Output: one TSV row per item and branch: present / CHANGED (with the lines not found).
import json, re, subprocess, sys

repo, fjson, ijson = sys.argv[1:4]
branches = sys.argv[4:]

def norm(t):
    return re.sub(r'\s+', '', t)

def code_lines(code):
    out = []
    for ln in code.split('\n'):
        s = re.sub(r'/\*.*?\*/', '', ln)
        s = re.sub(r'//.*', '', s).strip()
        if not s or s in ('{', '}', '...', 'else', '{...}') or s.startswith('...'):
            continue
        out.append(s)
    return out

def branch_text(br):
    files = subprocess.run(['git', '-C', repo, 'ls-tree', '-r', '--name-only', br, 'src/solver'],
                           capture_output=True, text=True).stdout.split()
    txt = {}
    for f in files:
        if f.endswith(('.c', '.h', '.dat')):
            r = subprocess.run(['git', '-C', repo, 'show', f'{br}:{f}'], capture_output=True)
            txt[f] = norm(r.stdout.decode('latin-1'))
    return txt

items = [('finding %d' % f['n'], f['code']) for f in json.load(open(fjson))]
items += [(k, v) for k, v in json.load(open(ijson)).items()]
texts = {b: branch_text(b) for b in branches}
print('item\t' + '\t'.join(branches))
for name, code in items:
    lines = code_lines(code)
    row = [name]
    for b in branches:
        allt = ''.join(texts[b].values())
        miss = [l for l in lines if norm(l) not in allt]
        row.append('present' if not miss else 'CHANGED (%d of %d lines): %s' % (len(miss), len(lines), ' | '.join(miss)[:300]))
    print('\t'.join(row))
