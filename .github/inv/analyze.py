import re, sys
dump, defined_path = sys.argv[1], sys.argv[2]
defined = set(l.strip() for l in open(defined_path))
cls = None; meth = None; methods = {}
for line in open(dump, encoding='utf-8', errors='replace'):
    m = re.search(r"Class descriptor\s*:\s*'([^']+)'", line)
    if m: cls = m.group(1); meth = None; continue
    m = re.match(r"\s+name\s*:\s*'([^']*)'", line)
    if m and cls: meth = (cls, m.group(1)); methods.setdefault(meth, []); continue
    if meth and '|' in line:
        methods[meth].append(line.rstrip())
boot = ('Ljava/','Landroid/','Ldalvik/','Ljavax/','Lorg/json/','Lsun/','Llibcore/','Lorg/xml','Lorg/w3c')
want = sys.argv[3] if len(sys.argv) > 3 else 'SortMakerRow'
for (c, n), lines in methods.items():
    if want not in n: continue
    refs = set()
    for l in lines: refs.update(re.findall(r"(\[*L[A-Za-z0-9_$/\-]+;)", l))
    refs = {r.lstrip('[') for r in refs}
    app = sorted(r for r in refs if not r.startswith(boot))
    print(f'== {c} {n}: {len(lines)} insns, missing: {[r for r in app if r not in defined]}')
    print('   refs:', app)
