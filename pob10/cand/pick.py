# pick.py <s1dir> <out.tsv> : per seed skill, the row of each intended ascendancy + the best ascendancy row (emit.lua format)
import sys, glob, os
SEED_ASC = {
    'Lightning Arrow': ['Deadeye'], 'Essence Drain': ['Lich'], 'Contagion': ['Lich'], 'Galvanic Rounds': ['Tactician'], 'Stormblast Bolts': ['Tactician'],
    'Boneshatter': ['Smith of Kitava', 'Titan'], 'Rolling Slam': ['Smith of Kitava', 'Titan'], 'Shield Wall': ['Smith of Kitava', 'Titan'], 'Shockwave Totem': ['Titan'],
    'Rampage': ['Shaman'], 'Maul': ['Shaman'], 'Furious Slam': ['Shaman'], 'Spark': ['Stormweaver'], 'Arc': ['Stormweaver'], 'Orb of Storms': ['Stormweaver'],
    'Ice Strike': ['Invoker'], 'Tempest Flurry': ['Invoker'], 'Dart Traps': ['Infiltrator'], 'Unearth': ['Gemling Legionnaire'], 'Raise Zombie': ['Gemling Legionnaire'],
    'Skeletal Frost Mage': ['Lich', 'Gemling Legionnaire'], 'Skeletal Storm Mage': ['Lich', 'Gemling Legionnaire'], 'Skeletal Brute': ['Gemling Legionnaire'],
    'Summon Infernal Hound': ['Infernalist'], 'Raging Spirits': ['Infernalist'], 'Skeletal Arsonist': ['Infernalist'], 'Ravenous Swarm': ['Infernalist'], 'Living Bomb': ['Infernalist'],
    'Cyclone': ['Knight', 'Master at Arms'], 'Worldcutter': ['Knight', 'Master at Arms'],
}
rows = []
for f in sorted(glob.glob(os.path.join(sys.argv[1], 's1_*.tsv'))):
    for line in open(f, encoding='utf-8'):
        p = line.rstrip('\n').split('\t')
        if len(p) >= 16: rows.append(p)
out = []
for lab in sorted({p[1] for p in rows}):
    rs = [p for p in rows if p[1] == lab]
    want = set(SEED_ASC.get(lab.split(' + ')[-1], []))
    if lab.startswith('Demon Magus'): want = {'Infernalist'}
    best = max([p for p in rs if p[6] != 'Acolyte of Chayula'] or rs, key=lambda p: float(p[8]))  # Chayula: Purple Flames default 10 stacks (collect-by-hand condition)
    sel = [p for p in rs if p[6] in want]
    if best not in sel: sel.append(best)
    for p in sel:
        # kind,label,skill,cls,asc,w,dps,score,norm,grade,condF,sups,spirit,picked,nodes,statset,why
        out.append([p[0], p[1], p[4], p[5], p[6], p[3], p[7], p[8], '0', p[9], p[10], p[11], p[12], p[13], p[14], p[15], p[16] if len(p) > 16 else '', 'intended' if p[6] in want else 'best'])
with open(sys.argv[2], 'w', encoding='utf-8') as fo:
    for r in out: fo.write('\t'.join(r) + '\n')
print(len(rows), 'rows ->', len(out), 'picked')
