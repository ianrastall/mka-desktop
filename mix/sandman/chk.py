import numpy as np,json
g=np.load('small.npy').astype(np.int16);E=json.load(open('edl.json'));R=24000/1001
s=g[:,::4,::4];m=s.mean((1,2))
d=np.r_[0,np.abs(np.diff(s,axis=0)).mean((1,2))];st={e[0] for e in E}
for i in range(1,len(d)):
    if i not in st:
        a=np.sort(np.r_[d[max(0,i-6):i],d[i+1:i+7]])[-2]
        if d[i]>18 and d[i]>2.2*a: print('jump inside a clip at',round(i/R,2),round(d[i],1))
# flashes: swings of brightness, whole picture and quarters
def worst(x):
    ext=[];cur=x[0];dirn=0;last=x[0];w=[]
    for i,v in enumerate(x):
        if dirn>=0 and v>last: last=v;dirn=1
        elif dirn<=0 and v<last: last=v;dirn=-1
        elif abs(v-last)>=26: w.append(i);last=v;dirn=-dirn
    w=np.array(w); 
    return [(int(((w>=i)&(w<i+R)).sum()),round(i/R,1)) for i in w if ((w>=i)&(w<i+R)).sum()>6]
print('whole',worst(m)[:12])
for n,q in enumerate([s[:,:22,:30],s[:,:22,30:],s[:,22:,:30],s[:,22:,30:]]): print('quarter',n,worst(q.mean((1,2)))[:12])
print('dark clips',[ (round(a/R,1),round(float(m[a:a+n].mean()),1)) for a,n,f,*_ in E if m[a:a+n].mean()<14])
print('last',[(t,round(float(m[int(t*R)]),1)) for t in range(286,294)])
