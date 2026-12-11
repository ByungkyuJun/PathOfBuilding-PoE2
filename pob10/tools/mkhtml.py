# -*- coding: utf-8 -*-
# mkhtml.py <map.md> <xmlDir[;xmlDir2...]> <out.html> <title> <notes.md|-> [finals.tsv]
# Builds a self-contained HTML report from a ranking table (markdown) and the build XML files:
# every row gets its PoB import code (deflate + url-safe base64 of the XML) with a copy button.
# finals.tsv (optional): tab file with header; columns label, asc, plus anything -> shown as a second table.
import sys, os, re, io, zlib, base64, html, csv, datetime

mapmd, xmldirs, outp, title, notes = sys.argv[1:6]
finals = sys.argv[6] if len(sys.argv) > 6 else None
xmldirs = xmldirs.split(';')


def norm(s):
    return re.sub(r"[^A-Za-z0-9]", "", s)


files = {}
for d in xmldirs:
    for f in os.listdir(d):
        if f.endswith('.xml'):
            m = re.match(r"\d+_(.+)_([^_]+)\.xml$", f)
            if m:
                files[(m.group(1).lower(), m.group(2).lower())] = os.path.join(d, f)


pt = os.environ.get('MKHTML_PATHS')
if pt:
    for i, line in enumerate(io.open(pt, encoding='utf-8')):
        c = line.rstrip('\n').split('\t')
        if i and len(c) >= 4 and os.path.exists(c[3]):
            files[(norm(c[1]).lower(), norm(c[2]).lower())] = c[3]


KO = {}
for kf in os.environ.get('MKHTML_KO', '').split(';'):
    if kf and os.path.exists(kf):
        for line in io.open(kf, encoding='utf-8'):
            if kf.endswith('.tsv'):
                c = line.rstrip('\n').split('\t')
                if len(c) == 2: KO.setdefault(c[0], c[1])
                continue
            m = re.match(r'\s*\["((?:[^"\\]|\\.)+)"\]\s*=\s*"((?:[^"\\]|\\.)*)",?\s*$', line)
            if m and len(m.group(1)) < 60:
                KO.setdefault(m.group(1).replace('\\"', '"'), m.group(2).replace('\\"', '"'))
MISS = set()


def ko_tok(t):
    k = t.strip()
    if not k:
        return t
    if k in KO:
        return KO[k]
    m = re.match(r"^(.*) (I|II|III|IV|V)$", k)
    if m and m.group(1) in KO:
        return KO[m.group(1)] + ' ' + m.group(2)
    if re.search(r'[A-Za-z]{3}', k) and not re.search(r'[가-힣]', k):
        MISS.add(k)
    return k


def ko_cell(c, with_en=False):
    parts = re.split(r'(\s*\+\s*|\s*,\s*|\s*/\s*)', c)
    out = ''.join(p if i % 2 else ko_tok(p) for i, p in enumerate(parts))
    if with_en and out != c:
        return '%s<br><small>%s</small>' % (html.escape(out), html.escape(c))
    return html.escape(out)


def cells_html(r, hd, skip=-1):
    o = []
    for i, c in enumerate(r):
        if i == skip:
            continue
        h = hd[i] if i < len(hd) else ''
        if i == 1:
            o.append('<td>%s</td>' % ko_cell(c, True))
        elif i == 2 or '보조' in h or '고유' in h:
            o.append('<td>%s</td>' % ko_cell(c))
        else:
            o.append('<td>%s</td>' % html.escape(c))
    return ''.join(o)


BAD = {}
bf = os.environ.get('MKHTML_BAD')
if bf and os.path.exists(bf):
    for line in io.open(bf, encoding='utf-8'):
        c = line.rstrip('\n').split('\t')
        if len(c) == 2: BAD[c[0]] = c[1]
DROPPED = []
CHASE = ('Mageblood', "Kalandra's Touch")


def invalid(label):
    parts = [x.strip() for x in re.split(r'\s*\+\s*', label)]
    if len(parts) > 1 and parts[0] == 'Demon Magus':
        for x in parts[1:]:
            if x in BAD and BAD[x] != 'tree':
                return '아이템이 부여하는 스킬(%s)은 젬이 아니라 악마 신관 소켓에 넣을 수 없음' % x
    for x in parts:
        if BAD.get(x) in ('unique', 'unique?', 'unknown'):
            return '고유 아이템이 부여하는 스킬(%s)이라 젬 빌드가 아님' % x
    return None


def cost_td(path):
    if not path or not os.path.exists(path):
        return '<td class="na">-</td>'
    xml = io.open(path, encoding='utf-8', errors='replace').read()
    slots = set(re.findall(r'<Slot [^>]*itemId="(\d+)"', xml)) - {'0'}
    un = []
    for m in re.finditer(r'<Item id="(\d+)"[^>]*>\s*Rarity: UNIQUE\s*\n\s*([^\n]+)', xml):
        if m.group(1) in slots:
            un.append(m.group(2).strip())
    if any(u in CHASE for u in un): g, cl = '매우 높음', 'c4'
    elif len(un) >= 3: g, cl = '높음', 'c3'
    elif len(un) >= 1: g, cl = '중간', 'c2'
    else: g, cl = '낮음', 'c1'
    return '<td class="%s" title="%s">%s%s</td>' % (cl, html.escape(', '.join(un)), g, (' <small>고유 %d</small>' % len(un)) if un else '')


def code_td(path):
    c = code_for(path)
    return '<input class="code" readonly value="%s"><button class="cp">복사</button>' % c


def code_for(path):
    xml = open(path, 'rb').read()
    return base64.b64encode(zlib.compress(xml, 9)).decode().replace('+', '-').replace('/', '_')


def parse_md(path):
    rows, head = [], None
    for line in io.open(path, encoding='utf-8'):
        if not line.startswith('|'):
            continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if head is None:
            head = cells
            continue
        if set(cells[0]) <= set('-: '):
            continue
        rows.append(cells)
    return head, rows


head, rows = parse_md(mapmd)
E = html.escape
missing = []
body = []
codes = []
for r in rows:
    label, asc = r[1], r[2]
    why = invalid(label)
    if why:
        DROPPED.append((r[0], label, asc, why)); continue
    path = files.get((norm(label).lower(), norm(asc).lower()))
    if not path:
        missing.append(label + ' / ' + asc)
    cls = 'excl' if r[0] in ('제외', '미계산') else ''
    tds = cells_html(r, head)
    if path:
        codes.append(1)
        btn = code_td(path)
    else:
        btn = '<span class="na">없음</span>'
    body.append('<tr class="%s">%s%s<td>%s</td></tr>' % (cls, tds, cost_td(path), btn))

fin_html = ''
if finals and os.path.exists(finals):
    fr = list(csv.reader(io.open(finals, encoding='utf-8'), delimiter='\t'))
    fh, fb = fr[0], fr[1:]
    xi = fh.index('xml') if 'xml' in fh else -1
    trs = []
    for r in fb:
        why = invalid(r[1])
        if why:
            DROPPED.append(('최종 ' + r[0], r[1], r[2], why)); continue
        tds = cells_html(r, fh, xi)
        btn = '<span class="na">없음</span>'
        if xi >= 0 and len(r) > xi and os.path.exists(r[xi]):
            codes.append(1)
            btn = code_td(r[xi])
        trs.append('<tr>%s%s<td>%s</td></tr>' % (tds, cost_td(r[xi] if xi >= 0 and len(r) > xi else None), btn))
    fin_html = '<h2>스타터에서 이어지는 최종판</h2><div class="wrap"><table><thead><tr>%s<th>비용 등급</th><th>PoB 코드</th></tr></thead><tbody>%s</tbody></table></div>' % (
        ''.join('<th>%s</th>' % E(c) for i, c in enumerate(fh) if i != xi), ''.join(trs))

notes_html = ''
if notes != '-' and os.path.exists(notes):
    out, inlist = [], False
    for line in io.open(notes, encoding='utf-8'):
        line = line.rstrip('\n')
        if line.startswith('## '):
            if inlist: out.append('</ul>'); inlist = False
            out.append('<h2>%s</h2>' % E(line[3:]))
        elif line.startswith('- '):
            if not inlist: out.append('<ul>'); inlist = True
            out.append('<li>%s</li>' % re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', E(line[2:])))
        elif line.strip():
            if inlist: out.append('</ul>'); inlist = False
            out.append('<p>%s</p>' % re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', E(line)))
    if inlist: out.append('</ul>')
    notes_html = '\n'.join(out)

css = '''
:root{--bg:#fbfaf7;--fg:#1f2328;--mut:#667085;--line:#e3e0d8;--acc:#9a5b13;--card:#fff;--ok:#1a7f37;--bad:#b42318}
@media(prefers-color-scheme:dark){:root{--bg:#15171a;--fg:#e6e6e6;--mut:#98a2b3;--line:#2c3036;--acc:#e0a458;--card:#1c1f23;--ok:#4ac26b;--bad:#f97066}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:14px/1.55 "Segoe UI","Malgun Gothic",system-ui,sans-serif}
main{max-width:1500px;margin:0 auto;padding:28px 20px 60px}h1{font-size:24px;margin:0 0 4px}h2{font-size:17px;margin:30px 0 10px;border-bottom:1px solid var(--line);padding-bottom:6px}
.sub{color:var(--mut);margin-bottom:18px}.wrap{overflow:auto;border:1px solid var(--line);border-radius:10px;background:var(--card)}
table{border-collapse:collapse;width:100%;font-size:13px}th,td{padding:7px 9px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top;white-space:nowrap}
td:nth-last-child(3),td:nth-last-child(5){white-space:normal;min-width:220px}th{position:sticky;top:0;background:var(--card);font-weight:600;color:var(--mut);z-index:1}
tbody tr:hover{background:rgba(154,91,19,.07)}tr.excl td{color:var(--mut)}
button.cp{font:inherit;font-size:12px;padding:3px 9px;border:1px solid var(--acc);color:var(--acc);background:transparent;border-radius:6px;cursor:pointer}
button.cp.done{background:var(--acc);color:var(--bg)}.na{color:var(--mut)}ul{margin:6px 0 6px 18px;padding:0}li{margin:3px 0}
input.code{font:11px Consolas,monospace;width:230px;padding:3px 6px;border:1px solid var(--line);border-radius:6px;background:var(--bg);color:var(--fg);margin-right:6px}small{color:var(--mut)}td.c1{color:var(--ok)}td.c3{color:var(--acc)}td.c4{color:var(--bad);font-weight:600}
input#q{font:inherit;padding:7px 10px;border:1px solid var(--line);border-radius:8px;background:var(--card);color:var(--fg);width:280px;margin:0 0 10px}
'''
js = '''
document.querySelectorAll('input.code').forEach(i=>i.addEventListener('focus',()=>i.select()));
document.querySelectorAll('button.cp').forEach(b=>b.addEventListener('click',async()=>{const i=b.previousElementSibling;const t=i.value;
try{await navigator.clipboard.writeText(t)}catch(e){i.select();document.execCommand('copy')}
b.classList.add('done');b.textContent='복사됨';setTimeout(()=>{b.classList.remove('done');b.textContent='복사'},1500)}));
const q=document.getElementById('q');q.addEventListener('input',()=>{const s=q.value.toLowerCase();document.querySelectorAll('#t1 tbody tr').forEach(r=>{r.style.display=r.textContent.toLowerCase().includes(s)?'':'none'})});
'''

drop_html = ''
if DROPPED:
    drop_html = '<h2>뺀 행 (무효)</h2><ul>' + ''.join('<li>%s위 %s (%s): %s</li>' % (E(a), ko_cell(b), ko_cell(c), E(d)) for a, b, c, d in DROPPED) + '</ul>'

doc = '''<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title><style>%s</style></head><body><main>
<h1>%s</h1><div class="sub">생성 %s · PoB 코드는 Path of Building(PoE2) → Import/Export → Import from code 에 붙여넣기</div>
%s
%s
<h2>스타터 순위 (맵핑 기준)</h2><input id="q" placeholder="스킬·전직 검색">
<div class="wrap"><table id="t1"><thead><tr>%s<th>비용 등급</th><th>PoB 코드</th></tr></thead><tbody>%s</tbody></table></div>
%s
</main><script>%s</script></body></html>''' % (
    E(title), css, E(title), datetime.datetime.now().strftime('%Y-%m-%d %H:%M'), notes_html, fin_html,
    ''.join('<th>%s</th>' % E(c) for c in head), '\n'.join(body), drop_html, js)
io.open(outp, 'w', encoding='utf-8', newline='\n').write(doc)
print('dropped', len(DROPPED)); print('rows', len(rows), 'codes', len(codes), 'missing', len(missing))
print('untranslated', len(MISS), sorted(MISS)[:80])
for m in missing:
    print('MISSING', m)
