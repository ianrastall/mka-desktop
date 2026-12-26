import numpy as np, json
W,H=96,54; FT=1001/24000
out=[];allm=[]
for c in range(6):
    g=np.fromfile(f'g{c}.gray',np.uint8); g=g[:len(g)//(W*H)*(W*H)].reshape(-1,H,W)[:,:,12:84].astype(np.int16)
    n=len(g); t0=np.ceil(c*720/FT-1e-6)*FT
    d=np.r_[0,np.abs(np.diff(g,axis=0)).mean((1,2))]
    lv=g.mean((1,2))
    # a cut: a lone large change against its neighbours (repeated frames give zeros, so take the largest of a few)
    cut=[0]
    for i in range(1,n):
        a=d[max(0,i-9):i]; b=d[i+1:i+10]
        nb=max(np.sort(a)[-2:].mean() if len(a)>1 else 0, np.sort(b)[-2:].mean() if len(b)>1 else 0)
        lo=min(np.median(a) if len(a) else 0,np.median(b) if len(b) else 0)
        if d[i]>3+0.05*lv[i] and (d[i]>2.2*nb or d[i]>14 and d[i]>1.5*nb):
            if i-cut[-1]>=3: cut.append(i)
    cut.append(n)
    for a,b in zip(cut,cut[1:]):
        s=g[a:b]; m=d[a+1:b]
        out.append(dict(a=round(t0+a*FT,4),n=b-a,len=round((b-a)*FT,2),lv=round(float(lv[a:b].mean()),1),mo=round(float(m.mean()) if len(m) else 0,2),sd=round(float(s.std()),1),zero=round(float((m<.15).mean()) if len(m) else 0,2)))
    allm.append(n)
for i,s in enumerate(out): s['i']=i
json.dump(out,open('shots.json','w'))
L=np.array([s['len'] for s in out])
print('frames',allm,sum(allm),'shots',len(out),'median',np.median(L),'over .6 s',(L>.6).sum(),'over 2 s',(L>2).sum(),'over 10',(L>10).sum())
