# mkmap.py <measure all.tsv> <pick.tsv> <out.md> : starter MAPPING ranking (coordinator's 3rd-round rules)
# 1) one-hit first: lifeMult = one use / normal monster life (area level 79) >= 1  (also shows >=2 / >=3 margins for magic/rare/map life mods)
# 2) among one-hit builds: clear proxy = uses/s x targets per use, targets = max(AoE area (r/10)^2, chains+1, projectiles, minion limit)
#    then use-while-moving, then movement speed.  Boss DPS only as a pass/fail column (>= 300k).
# Minion DPS in PoB is one minion; shown as one / limit (upper bound, temporary minions do not all live at once).
import csv, sys
rows = list(csv.DictReader(open(sys.argv[1], encoding='utf-8'), delimiter='\t'))
pk = [l.rstrip('\n').split('\t') for l in open(sys.argv[2], encoding='utf-8')]
NEW = set(l.strip() for l in open('C:/workspace/PoB10-work/cand/newgems_1.0c.txt', encoding='utf-8'))
EXCL = {'Living Bomb': '의심: 다른 피해로 폭발시켜야 하는 씨앗을 시전 속도대로 계산'}
NOCALC = {'Dart Traps': '미계산: 함정 발동 주기(skill_is_triggered_when_your_hazard_triggers)', 'Contagion': '미계산: 본 피해 decay(base_decay_to_inflict_per_minute)'}
def F(x, d=0):
    try: x = float(x or 0)
    except ValueError: return str(x)
    if x >= 1e6: return f"{x/1e6:.2f}M"
    if x >= 1e3: return f"{x/1e3:.0f}k"
    return f"{x:.{d}f}"
def num(x):
    try: return float(x or 0)
    except ValueError: return 0.0
out = []
for r in rows:
    if 'LOADERR' in r.get('class', '') or not r.get('skill'): continue
    lab = r['file'][5:-4]
    key = None
    for p in pk:
        nm = p[1].replace(' ', '').replace("'", '').replace('+', '')
        if p[4] == r['asc'] and lab.startswith(nm): key = p
    label = key[1] if key else r['skill']
    rad, ch, pr = num(r['aoeRadius']), num(r['chain']), num(r['proj'])
    lim = num(r.get('minionLimit')) or num(r.get('minions'))
    tg = max(1.0, (rad / 10) ** 2, ch + 1 if ch else 1, pr, lim)
    ups = num(r['usesPerSec'])
    isMin = bool(r.get('minionDPSAll'))
    if isMin: ups = max(ups, 1.0)  # minions attack on their own; their speed is in DPS
    clear = ups * tg
    lm = num(r.get('lifeMult'))
    boss = num(r['fullDPS']) or num(r['bossDPS'])
    if label.startswith('Demon Magus'): boss = num(r['bossDPS'])  # minion only: FullDPS also counts the player's copy of the socketed spell
    hit = num(r.get('hitDPS'))
    ail = num(r.get('ailDPS'))
    note = []
    sk = r['skill']
    base = label.split(' + ')[-1]
    if base in EXCL: note.append(EXCL[base])
    if base in NOCALC: note.append(NOCALC[base])
    if base in NEW or sk in NEW: note.append('신규(전용 효과 미계산)')
    if 'Hound' in sk: note.append('화상 오라·Command 폭발 미계산(하한)')
    if not r['aoeRadius'] and not num(r['chain']) and num(r['proj']) <= 1 and not lim: note.append('범위 반경 미출력(PoB에 기본 반경 없음) — 대상 수 1은 하한')
    if isMin and num(r.get('minionDPSAll')) == 0: note.append('소환수 주 스킬 DPS 0 — 보스 DPS는 FullDPS 합계만(소환수 수 반영 여부 미확인)')
    if num(r['perUse']) == 0 and boss > 0: note.append('지속 피해 — 1회 피해 없음(1타 판정 불가)')
    if base in ('Detonate Dead', 'Decompose'): note.append('시체 필요(조건부, 시체 공급 미계산)')
    if label.startswith('Demon Magus'): note.append('Magus 마나 미계산(가동률 100%)')
    if ail > 2 * hit > 0: note.append(f"보스 DPS 대부분 출혈/점화(치명 {num(r.get('ailCritPct')):.0f}% 가정, 같은 대상 계속 타격) — 맵핑은 타격값")
    excl = base in EXCL or base in NOCALC
    out.append(dict(r=r, label=label, lm=lm, tg=tg, clear=clear, boss=boss, hit=hit, isMin=isMin, note=note, excl=excl,
                    sups=key[11] if key else '', spirit=key[12] if key else ''))
out.sort(key=lambda o: (o['excl'], -(o['lm'] >= 1), -o['clear'], not (o['isMin'] or o['r'].get('moveUse') == 'yes'), -num(o['r']['moveSpeed'])))
H = ['순', '구성', '전직', '1타 생명력 배수(일반=1)', '1회 피해', '사용/초', '대상 수(면적·연쇄·투사체·소환)', '맵핑 지표(사용/초×대상)', '사용 중 이동', '이동속도', '반복 버튼',
     '보스 DPS(30만 통과)', '소환수 1마리 / 한도 DPS', 'EHP', '저항 화/냉/번', '보조 5(리니지 제외)', '정신력', '비고']
L = ['| ' + ' | '.join(H) + ' |', '|' + '|'.join(['---'] * len(H)) + '|']
for i, o in enumerate(out, 1):
    r = o['r']
    btn = [b for b in r['pressed'].split(',') if b and b not in ('Demon Form', 'Elemental Storm')]  # ascendancy toggles, not repeated
    mn = ''
    if o['isMin']:
        lm_ = num(r.get('minionLimit')) or num(r.get('minions')) or 1
        one = num(r['minionDPSAll']) / max(num(r.get('minionLimit')) or 1, 1)
        mn = f"{F(one)} / {F(one * lm_)} (×{lm_:.0f})"
    bossTxt = f"{F(o['boss'])} {'✔' if o['boss'] >= 3e5 else '✘'}"
    rk = '제외' if o['excl'] else str(i)
    L.append(f"| {rk} | {o['label']} | {r['asc']} | {o['lm']:.2f}{' ✔' if o['lm'] >= 1 else ''} | {F(r['perUse'])} | {num(r['usesPerSec']):.2f} | {o['tg']:.0f} | {o['clear']:.1f} | {'자동(소환수)' if o['isMin'] else r.get('moveUse','')} | "
             f"{num(r['moveSpeed']):.2f} | {len(btn)} ({','.join(btn) or '지속형'}) | {bossTxt} | {mn} | {F(r['ehp'])} | {r['fire']}/{r['cold']}/{r['light']} | {o['sups']} | {o['spirit']} | {'; '.join(o['note'])} |")
open(sys.argv[3], 'w', encoding='utf-8').write('\n'.join(L) + '\n')
print(len(out), 'rows')
