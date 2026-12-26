import numpy as np,json
R=24000/1001;T=np.load('beats.npy');S=json.load(open('shots.json'));END=round(293.7607*R)
cutf=[round(s['a']*R) for s in S];P=[[-1,-1,None]]
for l in open('faces.txt'):
    l=l.split()
    if not l: continue
    b=3+4*int(l[0])
    if P[-1][0]>=0 and end!=b: print('bar',l[0],'does not follow on:',end,b)
    for w in l[1:]:
        if w.endswith('K'): P.append([b,-1,None]);b+=int(w[:-1]);continue
        n,t=w.split('@');z=None
        if ':' in t: t,z=t.split(':');z=[float(v) for v in z.split(',')]
        if t[0]=='%': k,o=t[1:].split('+');f=round(S[int(k)]['a']*R)+round(float(o)*R)
        else: f=round(float(t)*R)
        P.append([b,f,z]);b+=0 if n=='E' else int(n)
    end=b
E=[]
for i,(b,f,z) in enumerate(P):
    a=0 if b<0 else round(T[b]*R);e=END if i+1==len(P) else round(T[P[i+1][0]]*R);E.append([a,e-a,f,z])
used=[]
for a,n,f,z in E:
    if f<0: continue
    s=max(k for k in range(len(S)) if cutf[k]<=f)
    ins=[c for c in cutf if f<c<f+n]
    if ins: print(f'{a/R:6.2f} film {f/R:.2f} for {n/R:.2f} cut inside at',[round((c-f)/R,2) for c in ins],f'#{s} {S[s]["a"]:.2f}+{S[s]["len"]}')
    for g,m,o in used:
        x=min(f+n,g+m)-max(f,g)
        if x>0: print(f'{a/R:6.2f} repeats film {f/R:.2f} from {o/R:.2f}, {x/R:.2f} s')
    used.append((f,n,a))
json.dump(E,open('edl.json','w'));print(len(E),'clips',sum(e[1] for e in E),'of',END)
