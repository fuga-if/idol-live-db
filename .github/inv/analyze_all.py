import re,sys,collections
defined=set(l.strip() for l in open(sys.argv[1]))
refs=collections.Counter(); where={}
cur=None
rx=re.compile(r'L[A-Za-z0-9_$/]+;')
for f in sys.argv[2:]:
    for line in open(f,errors='replace'):
        if "Class descriptor" in line:
            m=re.search(r"'(.*)'",line); cur=m.group(1) if m else None; continue
        if '|' not in line: continue
        for t in rx.findall(line.split('|',1)[1]):
            if t.startswith(('Lcom/fugaif','Luniffi','Lcom/sun/jna')) or re.match(r'L[A-Za-z0-9]{1,3}/[A-Za-z0-9$]+;',t):
                refs[t]+=1; where.setdefault(t,cur)
miss=[t for t in refs if t not in defined]
print("checked app/obfuscated refs:",len(refs),"missing:",len(miss))
for t in sorted(miss)[:80]: print("MISSING",t,"refs",refs[t],"first from",where[t])
