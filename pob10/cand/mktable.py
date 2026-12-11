# mktable.py <measure all.tsv> <pick.tsv> <out.md> : starter table (markdown) from measure.lua output
import csv, sys
rows = list(csv.DictReader(open(sys.argv[1], encoding='utf-8'), delimiter='\t'))
pk = []
for l in open(sys.argv[2], encoding='utf-8'):
    p = l.rstrip('\n').split('\t'); pk.append(p)
NEW = set(l.strip() for l in open('C:/workspace/PoB10-work/cand/newgems_1.0c.txt', encoding='utf-8'))
ML = 24852
def f(x):
    x = float(x or 0)
    return f"{x/1e3:.1f}k" if x >= 1e3 else f"{x:.0f}"
out = []
for r in rows:
    lab = r['file'][5:-4]
    boss = max(float(r['fullDPS'] or 0), 0) or float(r['bossDPS'] or 0)  # FullDPS: CombinedDPS is per-use for showAverage skills (CalcOffence:6629)
    key = None
    for p in pk:
        if p[4] == r['asc'] and lab.startswith(p[1].replace(' ', '').replace("'", '')): key = p
    cov = []
    if r['aoeRadius']: cov.append(f"반경{r['aoeRadius']}")
    if r['proj'] and r['proj'] != '1': cov.append(f"투사체{r['proj']}")
    if r['chain'] and r['chain'] not in ('0', ''): cov.append(f"연쇄{r['chain']}")
    if r['minions'] and r['minions'] not in ('0', ''): cov.append(f"소환{r['minions']}")
    btn = [b for b in r['pressed'].split(',') if b and b not in ('Demon Form', 'Elemental Storm')]
    sk = r['skill']
    isMin = 'Minion' in sk or any(w in sk for w in ('Summon', 'Raise', 'Raging Spirits', 'Ravenous Swarm', 'Unearth'))
    out.append(dict(r=r, boss=boss, sec=ML / max(boss, 1), cov=' '.join(cov) or '-', btn=btn, sups=key[11] if key else '', spirit=key[12] if key else '',
                    new=sk in NEW or any(w in sk for w in ('Worldcutter', 'Galvanic', 'Cyclone')), atk=r['weaponBack'] == '1', isMin=isMin))
out.sort(key=lambda o: (o['atk'], -o['boss']))
L = ['| 순 | 스킬 | 전직 | 보스 DPS | 타격 DPS | 일반몹 1마리(24.9k) 처치 초 | 1회 피해(소환수=1마리 1타) | 범위 | 반복 버튼 | 등급 | EHP | 미계산 스탯 | 보조 5 | 정신력 | 비고 |',
     '|' + '|'.join(['---']*3 + ['---:']*4 + ['---']*3 + ['---:']*2 + ['---']*3) + '|']
for i, o in enumerate(out, 1):
    r = o['r']; note = []
    if o['atk']: note.append('공격: 장비가 방어만(gear-gen 무기 0), 맨 기반 무기 — 과소')
    if o['new']: note.append('신규(전용 효과 미계산)')
    if sk := r['skill']:
        if sk == 'Living Bomb': note.append('의심: 다른 피해로 폭발시켜야 하는 씨앗인데 시전 속도대로 계산, 폭탄 수 미계산')
        if 'Hound' in sk: note.append('화상 오라·Command 폭발 미계산(하한)')
        if sk.startswith('Dart'): note.append('사용/초 0 — 덫 시전 미계산')
    if float(r.get('ailDPS') or 0) > 2 * float(r.get('hitDPS') or 0) > 0:
        note.append(f"보스 DPS 대부분 출혈/점화 — 강한 1개만 적용·누적 시 치명 {float(r.get('ailCritPct') or 0):.0f}% 가정(PoB 모델, 같은 대상 계속 타격)")
    btn = o['btn']
    L.append(f"| {i} | {r['skill']} | {r['asc']} | {f(o['boss'])} | {f(r.get('hitDPS'))} | {o['sec']:.2f} | {f(r['perUse'])} | {o['cov']} | {len(btn)} ({','.join(btn) or '없음: 지속형'}) | {r['grade']} | {f(r['ehp'])} | {r['unmapped']} | {o['sups']} | {o['spirit']} | {'; '.join(note)} |")
open(sys.argv[3], 'w', encoding='utf-8').write('\n'.join(L) + '\n')
print(len(out), 'rows')
