import numpy as np
z=np.load('flux.npz');fr=float(z['fr']);t0=float(z['t0'])
def nrm(e):
    k=np.ones(301)/301
    e=e-np.convolve(e,np.ones(41)/41,'same'); e=np.maximum(e,0)
    return e/(np.sqrt(np.convolve(e*e,k,'same'))+.02*e.max())
o=nrm(z['all'])+nrm(z['low'])*.7+nrm(z['mid'])*.7
o=np.convolve(o,np.exp(-.5*(np.arange(-4,5)/1.5)**2),'same')
P=fr*60/140.77
n=len(o);D=np.zeros(n);B=-np.ones(n,int)
r=np.arange(int(P*.7),int(P*1.4)); pen=-260*np.log(r/P)**2
for i in range(n):
    q=i-r; m=q>=0
    if m.any():
        s=D[q[m]]+pen[m]; j=s.argmax(); D[i]=o[i]+max(s[j],0) if s[j]>0 else o[i]; B[i]=q[m][j] if s[j]>0 else -1
    else: D[i]=o[i]
i=n-200+D[n-200:].argmax(); b=[]
while i>=0: b.append(i); i=B[i]
b=np.array(b[::-1]); T=b/fr+t0
np.save('beats.npy',T)
print(len(T),T[:5],T[-3:])
iv=np.diff(T)
for a in range(0,len(iv),32): print(a,round(T[a],2),'bpm',round(60/iv[a:a+32].mean(),2),'min/max',iv[a:a+32].min().round(3),iv[a:a+32].max().round(3))
# strength of each band at beat and by position in 4
def at(e):
    e=e/np.median(e[e>0]); return np.array([e[max(0,k-3):k+4].max() for k in b])
lo,mi=at(z['low']),at(z['mid'])
x=np.fromfile('song.f32','<f4');c=np.r_[0,np.cumsum(x.astype('f8')**2)]
for a in range(0,len(b),16):
    s=slice(a,a+16); L=lo[s];M=mi[s]
    e=[(c[min(len(c)-1,int(T[min(len(T)-1,k+4)]*22050))]-c[int(T[k]*22050)]) for k in range(a,min(len(b)-1,a+16),4)]
    print(a,round(T[a],2),'low',[round(float(L[i::4].mean()),1) for i in range(4) if len(L[i::4])],'mid',[round(float(M[i::4].mean()),1) for i in range(4) if len(M[i::4])],'dB',[int(round(10*np.log10(max(v,1e-9)/37000))) for v in e])
