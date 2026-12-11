# summarize.py <outdir> : human vs generated table from fit.lua logs
import sys, glob, re, os
rows = []
for f in sorted(glob.glob(os.path.join(sys.argv[1], '*.log.txt'))):
    s = open(f, encoding='utf-8', errors='ignore').read()
    b = re.search(r'^BUILD\t([^\t]+)\t([^\t]+)\tlv(\d+)\t(.*)$', s, re.M)
    h = re.search(r'^HUMAN\tM (\d+)\tlife (\d+)\tes (\d+)\tehp (\d+)\tres (\S+)\tspirit (-?\d+)', s, re.M)
    g = re.search(r'^GEN\tM (\d+)\tlife (\d+)\tes (\d+)\tehp (\d+)\tres (\S+)\tspirit (-?\d+)\tt=(\d+)s\tevals (\d+)', s, re.M)
    w = re.search(r'^WEAPON chosen: (.*?)  M', s, re.M)
    u = re.findall(r'^ITEM ([^:]+): (?!Gear Gen)(.+?) \[', s, re.M)
    if not (b and h and g):
        rows.append((os.path.basename(f), 'INCOMPLETE')); continue
    hm, gm = float(h.group(1)), float(g.group(1))
    he, ge = float(h.group(4)), float(g.group(4))
    rows.append((b.group(1), b.group(2), b.group(4), f"{hm:,.0f}", f"{gm:,.0f}", f"{gm/max(hm,1):.2f}", f"{he:,.0f}", f"{ge:,.0f}", f"{ge/max(he,1):.2f}", h.group(5), g.group(5), h.group(6), g.group(6), g.group(7), g.group(8), w.group(1) if w else '', '; '.join(f"{a}={b2}" for a, b2 in u)))
hdr = ('tag','class','skill','human DPS','gen DPS','DPS x','human EHP','gen EHP','EHP x','human res','gen res','human spirit','gen spirit','time s','evals','weapons','uniques')
print('| ' + ' | '.join(hdr) + ' |'); print('|' + '---|' * len(hdr))
for r in rows: print('| ' + ' | '.join(r) + ' |')
