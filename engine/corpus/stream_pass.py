# Fix pass that keeps the disk small: for each model the stock engine ran, run the fixed
# engine, compare the two .out files, write one row, then delete both .out files.
#   python3 stream_pass.py <work dir> <fixed engine> <corpus root> <out tsv> [jobs] [skip list]
# Resumes: ids already in <out tsv> are not rerun.
import os, subprocess, sys, importlib.util
from multiprocessing import Pool
W, FIX, ROOT, TSV = sys.argv[1:5]; J = int(sys.argv[5]) if len(sys.argv) > 5 else 2
H = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('cmp', os.path.join(H, 'compare_lib.py'))
cmp = importlib.util.module_from_spec(spec); spec.loader.exec_module(cmp)
ids = dict(l.rstrip('\n').split('|', 1) for l in open(os.path.join(W, 'ids.txt')))
def one(i):
    d = os.path.join(W, 'r', i)
    try:
        if open(os.path.join(d, 'stock.rc')).read().strip() != '0': return None
    except OSError: return None
    so = os.path.join(d, 'stock.out'); fo = os.path.join(d, 'fall_fixed.out')
    if not os.path.exists(so):   # stock .out removed earlier: run stock again
        subprocess.run(['sh', os.path.join(H, 'run_one.sh'), os.path.join(os.path.dirname(FIX), 'stock'), os.path.join(ROOT, ids[i]), d, '120'], capture_output=True)
        if not os.path.exists(so): return None
    subprocess.run(['sh', os.path.join(H, 'run_one.sh'), FIX, os.path.join(ROOT, ids[i]), d, '120'], capture_output=True)
    try: rc = open(os.path.join(d, 'fall_fixed.rc')).read().strip()
    except OSError: rc = 'missing'
    try: st = cmp.rpt(os.path.join(d, 'stock.rpt')); fr = cmp.rpt(os.path.join(d, 'fall_fixed.rpt'))
    except OSError: return None
    if rc != '0' or not os.path.exists(fo): row = [i, ids[i], f'no (rc {rc})'] + [''] * 10
    elif open(so, 'rb').read() == open(fo, 'rb').read(): row = [i, ids[i], 'yes'] + [''] * 10
    else:
        a, r = cmp.outdiff(so, fo)
        row = [i, ids[i], 'no', st['route'], fr['route'], st['runoff'], fr['runoff'], st['flood'], fr['flood'], st['outflow'], fr['outflow'], a, r]
    for f in (so, fo):
        if os.path.exists(f): os.remove(f)
    return '\t'.join(row)
done = set()
if os.path.exists(TSV): done = {l.split('\t')[0] for l in open(TSV)}
skip = set(open(sys.argv[6]).read().split()) if len(sys.argv) > 6 else set()
todo = [i for i in sorted(ids, key=int) if i not in done and i not in skip]
with Pool(J) as p, open(TSV, 'a') as out:
    if not done: out.write('id\tmodel\tidentical\troute_stock\troute_fix\trunoff_stock\trunoff_fix\tflood_stock\tflood_fix\tout_stock\tout_fix\tmax_abs_change\tmax_rel_change_pct\n')
    for row in p.imap_unordered(one, todo, chunksize=4):
        if row: out.write(row + '\n'); out.flush()
