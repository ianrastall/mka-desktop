import numpy as np,json,re
R=24000/1001;T=np.load('beats.npy');S=json.load(open('shots.json'))
END=round(293.7607*R)
cutf=[round(s['a']*R) for s in S]
P=[]
for l in open('plan.txt'):
    l=l.split('#')[0].split()
    if not l: continue
    b=3+4*int(l[0])
    for w in l[1:]:
        n,t=w.rstrip('?').split('@')
        
        if t[0]=='%':
            k,o=t[1:].split('+'); f=round(S[int(k)]['a']*R)+round(float(o)*R)
        else: f=round(float(t)*R)
        P.append([b,f]); b+= 0 if n=='E' else int(n)
# the opening rain runs from the very start to the first full bar
P=[[-1,round(75.25*R)]]+P
E=[]
for i,(b,f) in enumerate(P):
    a=0 if b<0 else round(T[b]*R); z=END if i+1==len(P) else round(T[P[i+1][0]]*R)
    E.append([a,z-a,f])
bad=0;used=[]
for a,n,f in E:
    ins=[c for c in cutf if f<c<f+n]
    if ins:
        s=max(k for k in range(len(S)) if cutf[k]<=f); bad+=1
        print(f'out {a/R:6.2f} film {f/R:.2f} for {n/R:.2f}: cut inside at',[round((c-f)/R,2) for c in ins],f'shot #{s} starts {S[s]["a"]:.2f} len {S[s]["len"]}')
    for g,m,o in used:
        if f<g+m and g<f+n: print(f'out {a/R:.2f} repeats film {f/R:.2f} already at {o/R:.2f}')
    used.append((f,n,a))
json.dump(E,open('edl.json','w'))
print(len(E),'clips',sum(e[1] for e in E),'frames of',END,'bad',bad)
