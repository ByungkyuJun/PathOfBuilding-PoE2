# rank.py — stage-1 ranking and validity check against tpl_xml (validation only, never a candidate source)
# python rank.py <s1dir> <N> [mode]   mode: raw | catnorm (default both, prints coverage for each)
import sys, glob, csv, statistics, collections, os
s1dir = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 300
rows = []
for f in sorted(glob.glob(os.path.join(s1dir, 's1_*.tsv'))):
    for line in open(f, encoding='utf-8'):
        p = line.rstrip('\n').split('\t')
        if len(p) < 16: continue
        rows.append(dict(kind=p[0], label=p[1], cat=p[2], w=p[3], skill=p[4], cls=p[5], asc=p[6], dps=float(p[7]), score=float(p[8]),
                         grade=p[9], condF=float(p[10]), sups=p[11], spirit=p[12], picked=p[13], nodes=p[14], statset=p[15], why=p[16] if len(p) > 16 else ''))
NEW = set(l.strip() for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'newgems_1.0c.txt'), encoding='utf-8') if l.strip())
for r in rows: r['new'] = '신규(전용 효과 미계산)' if (r['skill'] in NEW or r['label'].split(' + ')[-1] in NEW) else ''
print('rows', len(rows), 'candidates(skill)', len({r['label'] for r in rows}), 'asc', len({r['asc'] for r in rows}))
# category normalisation: score / median of the best-per-candidate score in its category
cat = lambda r: r['cat'].split('-')[0] if r['kind'] == 'direct' else 'meta'
best = {}
for r in rows:
    k = r['label']
    if k not in best or r['score'] > best[k]: best[k] = r['score']
med = {}
for c in {cat(r) for r in rows}:
    v = [best[r['label']] for r in rows if cat(r) == c and best[r['label']] > 0]
    med[c] = statistics.median(v) if v else 1
for r in rows: r['norm'] = r['score'] / max(med[cat(r)], 1)
# tpl reference pairs (skill name, ascendancy) from the 0.5.5 builds, DPS > 0
tpl = []
idx = glob.glob(os.path.join(os.path.dirname(s1dir.rstrip('/\\')), 'idx', 'part*.tsv'))
for f in idx:
    for line in open(f, encoding='utf-8'):
        p = line.rstrip('\n').split('\t')
        if len(p) > 6 and p[1] != 'ERR':
            try: d = float(p[5])
            except: continue
            if d > 0: tpl.append((p[3], p[2], d))
tpl.sort(key=lambda x: -x[2])
def coverage(sel, ref):
    s = {(r['skill'], r['asc']) for r in sel} | {(r['label'].split(' + ')[-1], r['asc']) for r in sel}
    sk = {r['skill'] for r in sel} | {r['label'].split(' + ')[-1] for r in sel}
    known = {r['skill'] for r in rows} | {r['label'].split(' + ')[-1] for r in rows}
    refk = [x for x in ref if x[0] in known]
    hit = sum(1 for x in refk if (x[0], x[1]) in s)
    hits = sum(1 for x in refk if x[0] in sk)
    return len(ref), len(refk), hit, hits
for mode in (sys.argv[3:] or ['raw', 'catnorm']):
    key = 'score' if mode == 'raw' else 'norm'
    sel = sorted(rows, key=lambda r: -r[key])[:N]
    print(f'== mode {mode}: top {N} of {len(rows)}')
    for lab, ref in (('tpl top30', tpl[:30]), ('tpl all', tpl)):
        n, nk, hit, hits = coverage(sel, ref)
        print(f'  {lab}: {n} builds, {nk} with skill in candidate set; skill x asc in top-N {hit}/{nk} ({100*hit/max(nk,1):.0f}%), skill in top-N {hits}/{nk} ({100*hits/max(nk,1):.0f}%)')
    c = collections.Counter(cat(r) for r in sel); print('  categories', dict(c))
    c = collections.Counter(r['grade'] for r in sel); print('  grades', dict(c))
    print('  new skills (1.0c, no statMap):', sum(1 for r in sel if r['new']), 'rows,', len({r['label'] for r in sel if r['new']}), 'candidates')
    c = collections.Counter(r['asc'] for r in sel); print('  ascendancies', len(c), c.most_common(8))
    for r in sel[:25]:
        print(f"   {r[key]:12.2f} {r['score']:12.0f} {r['grade']:8s} {'N' if r['new'] else ' '} {r['label'][:40]:40s} {r['asc']:22s} {r['sups'][:70]}")
    with open(os.path.join(s1dir, f'top_{mode}_{N}.tsv'), 'w', encoding='utf-8') as fo:
        for r in sel:
            fo.write('\t'.join(str(r[k]) for k in ('kind', 'label', 'skill', 'cls', 'asc', 'w', 'dps', 'score', 'norm', 'grade', 'condF', 'sups', 'spirit', 'picked', 'nodes', 'statset', 'why', 'new')) + '\n')
