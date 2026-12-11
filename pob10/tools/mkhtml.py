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
    path = files.get((norm(label).lower(), norm(asc).lower()))
    if not path:
        missing.append(label + ' / ' + asc)
    cls = 'excl' if r[0] in ('제외', '미계산') else ''
    tds = ''.join('<td>%s</td>' % E(c) for c in r)
    if path:
        codes.append(code_for(path))
        btn = '<button class="cp" data-i="%d">코드 복사</button>' % (len(codes) - 1)
    else:
        btn = '<span class="na">없음</span>'
    body.append('<tr class="%s">%s<td>%s</td></tr>' % (cls, tds, btn))

fin_html = ''
if finals and os.path.exists(finals):
    fr = list(csv.reader(io.open(finals, encoding='utf-8'), delimiter='\t'))
    fh, fb = fr[0], fr[1:]
    xi = fh.index('xml') if 'xml' in fh else -1
    trs = []
    for r in fb:
        tds = ''.join('<td>%s</td>' % E(c) for i, c in enumerate(r) if i != xi)
        btn = '<span class="na">없음</span>'
        if xi >= 0 and len(r) > xi and os.path.exists(r[xi]):
            codes.append(code_for(r[xi]))
            btn = '<button class="cp" data-i="%d">코드 복사</button>' % (len(codes) - 1)
        trs.append('<tr>%s<td>%s</td></tr>' % (tds, btn))
    fin_html = '<h2>스타터에서 이어지는 최종판</h2><div class="wrap"><table><thead><tr>%s<th>PoB 코드</th></tr></thead><tbody>%s</tbody></table></div>' % (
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
td:nth-last-child(2),td:nth-last-child(4){white-space:normal;min-width:220px}th{position:sticky;top:0;background:var(--card);font-weight:600;color:var(--mut);z-index:1}
tbody tr:hover{background:rgba(154,91,19,.07)}tr.excl td{color:var(--mut)}
button.cp{font:inherit;font-size:12px;padding:3px 9px;border:1px solid var(--acc);color:var(--acc);background:transparent;border-radius:6px;cursor:pointer}
button.cp.done{background:var(--acc);color:var(--bg)}.na{color:var(--mut)}ul{margin:6px 0 6px 18px;padding:0}li{margin:3px 0}
input#q{font:inherit;padding:7px 10px;border:1px solid var(--line);border-radius:8px;background:var(--card);color:var(--fg);width:280px;margin:0 0 10px}
'''
js = '''
const C=%s;
document.querySelectorAll('button.cp').forEach(b=>b.addEventListener('click',async()=>{const t=C[+b.dataset.i];
try{await navigator.clipboard.writeText(t)}catch(e){const a=document.createElement('textarea');a.value=t;document.body.appendChild(a);a.select();document.execCommand('copy');a.remove()}
b.classList.add('done');b.textContent='복사됨';setTimeout(()=>{b.classList.remove('done');b.textContent='코드 복사'},1500)}));
const q=document.getElementById('q');q.addEventListener('input',()=>{const s=q.value.toLowerCase();document.querySelectorAll('#t1 tbody tr').forEach(r=>{r.style.display=r.textContent.toLowerCase().includes(s)?'':'none'})});
''' % ('[' + ','.join('"%s"' % c for c in codes) + ']')

doc = '''<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title><style>%s</style></head><body><main>
<h1>%s</h1><div class="sub">생성 %s · PoB 코드는 Path of Building(PoE2) → Import/Export → Import from code 에 붙여넣기</div>
%s
%s
<h2>스타터 순위 (맵핑 기준)</h2><input id="q" placeholder="스킬·전직 검색">
<div class="wrap"><table id="t1"><thead><tr>%s<th>PoB 코드</th></tr></thead><tbody>%s</tbody></table></div>
</main><script>%s</script></body></html>''' % (
    E(title), css, E(title), datetime.datetime.now().strftime('%Y-%m-%d %H:%M'), notes_html, fin_html,
    ''.join('<th>%s</th>' % E(c) for c in head), '\n'.join(body), js)
io.open(outp, 'w', encoding='utf-8', newline='\n').write(doc)
print('rows', len(rows), 'codes', len(codes), 'missing', len(missing))
for m in missing:
    print('MISSING', m)
