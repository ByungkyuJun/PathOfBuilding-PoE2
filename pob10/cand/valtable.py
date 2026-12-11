# valtable.py <val.tsv> [ids...] -> markdown table rows
import sys, re
rows = {}
for line in open(sys.argv[1], encoding='utf-8'):
    p = line.rstrip('\n').split('\t')
    if len(p) >= 11: rows[p[0]] = p
ids = sys.argv[2:] or list(rows)
print('| 빌드 | 전직 | 주 스킬 | 작성자 DPS | 기본 DPS | 순환 DPS | 등급 | 점수 | 점수/작성자 | 핵심 근거 |')
print('|---|---|---|---:|---:|---:|---|---:|---:|---|')
def short(n):
    n = float(n)
    return f'{n/1e6:.2f}M' if n >= 1e6 else f'{n/1e3:.0f}k'
for i in ids:
    p = rows.get(i)
    if not p: continue
    why = re.split(r' \|\| | ;; ', p[10])
    key = []
    for w in why:
        if w.startswith('조건 세트') or w.startswith('필수') or w.startswith('연속'):
            key.append(re.sub(r'\s+', ' ', w)[:110])
        elif w.startswith('설정 조건'):
            m = re.match(r'설정 조건 (\S+) x([\d.]+) → (\S+)', w)
            if m and float(m.group(2)) >= 1.15: key.append(f'{m.group(1)} x{m.group(2)} {m.group(3)}')
    a = float(p[3]) or 1
    print(f'| {i} | {p[1]} | {p[2]} | {short(p[3])} | {short(p[4])} | {short(p[5])} | {p[6]} | {short(p[7])} | {float(p[7])/a:.2f} | {"; ".join(key)[:300]} |')
