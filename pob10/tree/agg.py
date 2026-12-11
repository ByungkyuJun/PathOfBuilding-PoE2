"""Collect RESULT lines of rebuild12 runs into a markdown table.  python agg.py <outdir> [<outdir> ...]"""
import sys, glob, os, re

rows = []
for d in sys.argv[1:]:
    for f in sorted(glob.glob(os.path.join(d, '*.txt'))):
        res = [l for l in open(f, encoding='utf-8', errors='replace') if l.startswith('RESULT\t')]
        if not res:
            rows.append((os.path.basename(f)[:-4], None, d)); continue
        p = res[-1].rstrip('\n').split('\t')
        kv = {}
        for x in p[5:]:
            m = re.match(r'(\S+%?) (.*)', x)
            if m: kv[m.group(1)] = m.group(2)
        rows.append((p[1], dict(cls=p[2], skill=p[3], lv=p[4], **kv), d))

print('| build | class | skill | DPS% | EHP% | surv | points (main ws1 ws2) | notables new/orig | attr excess | jewels | evals | time |')
print('|---|---|---|---|---|---|---|---|---|---|---|---|')
n90 = n = 0
for tag, r, d in rows:
    if r is None:
        print(f'| {tag} | (no RESULT) | | | | | | | | | | |'); continue
    n += 1
    dps = float(r['dps%'])
    if dps >= 90: n90 += 1
    pts = r['points']
    ev = r['evals'].split()[0]
    print(f"| {tag} | {r['cls']} | {r['skill']} | {dps:.1f} | {r['ehp%']} | {r['surv']} | {pts} | {r['notables']} | {r['attrExcess']} | {r['jewels']} | {ev} | {r['t']} |")
print(f'\nDPS >= 90%: {n90}/{n}')
