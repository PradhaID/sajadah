# Research evidence: remaps cpfair tajweed offsets from the 2017 Tanzil text to v1.1.
# Run from a folder containing data/ (sources are listed in docs/RESEARCH.md):
#   data/uth2017.txt  data/uth.txt  data/taj.json
import json,collections,difflib,multiprocessing as mp
def L(p):
    r={}
    for l in open(p,encoding='utf-8-sig'):
        q=l.rstrip('\r\n').split('|')
        if len(q)==3:r[int(q[0]),int(q[1])]=q[2]
    return r
a,b=L('data/uth2017.txt'),L('data/uth.txt')
def job(x):
    k=x['surah'],x['ayah'];s,t=a[k],b[k];m={}
    for o in difflib.SequenceMatcher(None,s,t,autojunk=False).get_matching_blocks():
        for i in range(o.size):m[o.a+i]=o.b+i
    R=[]
    for n in x['annotations']:
        idx=[m[i] for i in range(n['start'],n['end']) if i in m]
        o=s[n['start']:n['end']]
        if not idx:R.append((n['rule'],'lost',k,o,''));continue
        g=t[min(idx):max(idx)+1]
        base=lambda z:''.join(c for c in z if c.isalpha() and c!='ـ')
        R.append((n['rule'],'exact' if g==o else 'same-letters' if base(g)==base(o) else 'review',k,o,g))
    return R
if __name__=='__main__':
    A=json.load(open('data/taj.json'))
    with mp.Pool(max(1,mp.cpu_count()//2)) as p: R=[y for r in p.imap_unordered(job,A,64) for y in r]
    print(collections.Counter(r[1] for r in R));bad=[r for r in R if r[1] in('lost','review')]
    print(collections.Counter(r[0] for r in bad));print(bad[:6])
    W='\u06d6\u06d7\u06d8\u06d9\u06da\u06db'
    print('waqf marks 2017',sum(c in W for v in a.values() for c in v),'v1.1',sum(c in W for v in b.values() for c in v))
