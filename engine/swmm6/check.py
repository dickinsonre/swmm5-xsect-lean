# Does OpenSWMM 6 carry the faults found in EPA SWMM 5.2.4?
# Each case is one small deck (from this repository's own generators or the issue decks),
# run on SWMM5 stock, SWMM5 with the 21 fixes, and SWMM6. The report values that the fix
# changes are compared: SWMM6 nearer the stock value means the fault carried over.
#   python3 engine/swmm6/check.py <swmm5 stock> <swmm5 fixed> <swmm6> <work dir>
import os, re, subprocess, sys
S5, F5, S6, W = sys.argv[1:5]
E = 'engine'
os.makedirs(W, exist_ok=True)

CASES = [  # label, finding/issue, shell command that writes W/x.inp
 ('slot area, SLOT 5 s', '5', f'python3 {E}/slot/slot_model.py {{d}}/x.inp SLOT 5 0.5 1.6'),
 ('Green-Ampt suite deck', '9', f'cd {{d}} && cp $OLDPWD/{E}/greenampt/ga_model.py . && python3 ga_model.py > /dev/null && cp $(ls -t *.inp | head -1) x.inp'),
 ('mitered culvert, slope 0.05', '14', f'python3 {E}/culvert/culvert_model.py {{d}}/x.inp 5 0.05'),
 ('grate inlet, steep street', '16', f'python3 {E}/inlets/inlet_model.py {{d}}/x.inp 0.20 P_BAR-50'),
 ('PID, RULE_STEP 15 min', '17', f'python3 {E}/controls/pid_model.py {{d}}/x.inp 00:15:00 -0.5 10 0'),
 ('V-notch weir partly open', '18', f'python3 {E}/regulators/vnotch_model.py {{d}}/x.inp 0.6 0.3'),
 ('bottom orifice, tailwater', '19', f'python3 {E}/regulators/bottom_model.py {{d}}/x.inp 0.2'),
 ('kinematic wave above full', '28', f'python3 {E}/kinwave/kw_model.py {{d}}/x.inp CUTOFF 30 1.8'),
 ('snow plowed to larger area', '29', f'python3 {E}/snow/snow_model.py {{d}}/x.inp 300 3600 2 1 0'),
 ('on-sag inlet under DW', '31', f'python3 {E}/inlets/inlet2_model.py {{d}}/x.inp GRATE ON_SAG TWO'),
 ('swale, 30-min wet step', '33', f'python3 {E}/swale/swale_model.py {{d}}/x.inp 1 30'),
 ('custom ellipses', '35 / #144', f'python3 {E}/usepa/i144_model.py {{d}}/x.inp'),
 ('CN 90, no evaporation', '36 / #206', f'python3 {E}/usepa/i206_model.py {{d}}/x.inp 0 && sed -i "s/^S1 80 0 2/S1 90 0 2/" {{d}}/x.inp'),
 ('ponded capture node', '#242', f'python3 {E}/inlets/inlet_model.py {{d}}/b.inp 0.02 P_BAR-50 1.5 && sed -e "s/^M1  17  3  0  0  0/M1  17  3  0  0  500/" -e "s/^P1  CIRCULAR  0.9/P1  CIRCULAR  0.3/" -e "/^\\[OPTIONS\\]/a ALLOW_PONDING YES" {{d}}/b.inp > {{d}}/x.inp'),
 ('side orifice past crown', '13 / #248', f'cp {E}/usepa/i248.inp {{d}}/x.inp'),
 ('SLOT + VARIABLE_STEP', '#247 / #238', f'cp {E}/usepa/i247.inp {{d}}/x.inp'),
 ('LID drain to own subcatchment', '#244', f'cp {E}/usepa/i244.inp {{d}}/x.inp'),
 ('rain barrel final storage', '#243', f'cp {E}/usepa/i243.inp {{d}}/x.inp'),
 ('adverse conduit drawn uphill', '#240', f'cp {E}/usepa/i240B.inp {{d}}/x.inp'),
 ('land use coverage 200%', '#230', f'cp {E}/usepa/i230.inp {{d}}/x.inp'),
 ('seepage above inflow', '#216', f'cp {E}/usepa/i216.inp {{d}}/x.inp'),
 ('weir below storage, no warning', '#207', f'cp {E}/usepa/i207.inp {{d}}/x.inp'),
 ('throttled storage outlet, EXTRAN', '#210', f'python3 {E}/usepa/storoutlet_model.py {{d}}/x.inp EXTRAN'),
 ('zero transect roughness', '#218', f'cp {E}/usepa/i217.inp {{d}}/x.inp'),
 ('negative monthly evap adjustment', '20', f'cd {{d}} && python3 $OLDPWD/{E}/climate/climate_model.py . && cp adjneg.inp x.inp'),
 ('Hargreaves at 70 deg N in June', '21', f'cd {{d}} && python3 $OLDPWD/{E}/climate/climate_model.py . && cp harg70.inp x.inp'),
 ('CLOCKTIME 00:00:00, 7 s step', '24', f'python3 {E}/controls/clock_model.py {{d}}/x.inp 00:00:04 7 00:00:00'),
 ('lab flume, tiny volumes', '22', f'cp {E}/massbal/lab_flume.inp {{d}}/x.inp'),
]

def rpt(path):
    try: t = open(path, errors='ignore').read()
    except OSError: return {}
    def g(sec, lab):
        m = re.search(sec + r'.*?' + lab + r'\s*\.+\s*(-?[\d.]+|-?nan)', t, re.S)
        return m.group(1) if m else ''
    v = {'runoff %': g('Runoff Quantity Continuity', r'Continuity Error \(%\)'),
         'routing %': g('Flow Routing Continuity', r'Continuity Error \(%\)'),
         'outflow': g('Flow Routing Continuity', 'External Outflow'),
         'flooding': g('Flow Routing Continuity', 'Flooding Loss'),
         'exfil': g('Flow Routing Continuity', 'Exfiltration Loss'),
         'infil': g('Runoff Quantity Continuity', 'Infiltration Loss'),
         'surf runoff': g('Runoff Quantity Continuity', 'Surface Runoff'),
         'final storage': g('Flow Routing Continuity', 'Final Stored Volume'),
         'not converging %': (re.search(r'Steps Not Converging\s*:\s*([\d.]+)', t) or [0, ''])[1],
         'warnings': str(len(re.findall(r'WARNING \d+', t))),
         'errors': str(len(re.findall(r'ERROR \d+', t))),
         'evaporation': g('Runoff Quantity Continuity', 'Evaporation Loss'),
         'control actions': str(len(re.findall(r'setting changed', t)))}
    xs = re.findall(r'^\s+(E\d+|V\d+)\s+\S+ELLIPSE.*?(\d+\.\d+)\s*$', t, re.M)
    if xs: v['ellipse full flow'] = ' '.join(f'{a}={b}' for a, b in xs)
    lid = re.search(r'LID Performance Summary.*?\n\s+\S+\s+\S+\s+([\d. ]+)\n', t, re.S)
    if lid: v['LID row'] = ' '.join(lid.group(1).split())
    v['version'] = (re.search(r'VERSION ([\d.a-z-]+)', t) or re.search(r'EPA STORM WATER MANAGEMENT MODEL - VERSION ([\d.]+)', t) or [0, '5.2.4'])[1]
    return v

def run(exe, d, tag):
    r = subprocess.run(f'cd {d} && timeout 300 {exe} x.inp {tag}.rpt {tag}.out', shell=True, capture_output=True, text=True)
    return r.returncode

print('case\tfinding\tquantity\tswmm5 stock\tswmm5 fixed\tswmm6\tSWMM6 is')
for label, fid, cmd in CASES:
    d = os.path.join(W, re.sub(r'\W+', '_', label))
    os.makedirs(d, exist_ok=True)
    subprocess.run(cmd.format(d=d), shell=True, capture_output=True)
    if not os.path.exists(f'{d}/x.inp'): print(f'{label}\t{fid}\t(no deck)'); continue
    rc = [run(e, d, t) for e, t in ((S5, 's5'), (F5, 'f5'), (S6, 's6'))]
    a, b, c = rpt(f'{d}/s5.rpt'), rpt(f'{d}/f5.rpt'), rpt(f'{d}/s6.rpt')
    if not c: print(f'{label}\t{fid}\tSWMM6 rc {rc[2]}\t\t\t\tno report'); continue
    shown = 0
    for q in a:
        if q == 'version': continue
        x, y, z = a.get(q, ''), b.get(q, ''), c.get(q, '')
        if x == y == z: continue
        try:
            fx, fy, fz = float(x), float(y), float(z)
            if fx == fy: verdict = 'same as SWMM5' if abs(fz - fx) <= max(0.002, 1e-3 * abs(fx)) else 'different'
            else: verdict = 'nearer stock (carried)' if abs(fz - fx) < abs(fz - fy) else 'nearer fixed'
        except ValueError:
            verdict = 'same as stock' if z == x else ('same as fixed' if z == y else 'different')
        print(f'{label}\t{fid}\t{q}\t{x}\t{y}\t{z}\t{verdict}'); shown += 1
    if not shown: print(f'{label}\t{fid}\t(all report values equal)\t\t\t\tsame')
