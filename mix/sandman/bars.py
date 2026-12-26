import numpy as np
from scipy.signal import butter,sosfilt,stft
x=np.fromfile('song.f32','<f4');sr=22050
print(len(x)/sr)
hop=220
f,t,Z=stft(x,sr,nperseg=1024,noverlap=1024-hop,boundary=None)
A=np.log1p(1000*np.abs(Z))
fl=np.maximum(0,np.diff(A,axis=1))
fr=sr/hop
def env(lo,hi): return fl[(f>=lo)&(f<hi)].sum(0)
al=env(30,10000)
np.savez('flux.npz',low=env(30,120),mid=env(1500,6000),hi=env(6000,11000),all=al,fr=fr,t0=t[1])
# tempo: fit a constant grid
e=al-np.convolve(al,np.ones(101)/101,'same')
T=t[1:]
best=[]
for bpm in np.arange(120,160,.01):
    p=np.exp(-2j*np.pi*T*bpm/60); best.append((abs((e*p).sum()),bpm))
best.sort(reverse=True);print(best[:5])
b=best[0][1]
for a in range(0,int(T[-1]),20):
    m=(T>=a)&(T<a+20)
    r=[(abs((e[m]*np.exp(-2j*np.pi*T[m]*q/60)).sum()),q) for q in np.arange(130,150,.05)]
    q=max(r); z=(e[m]*np.exp(-2j*np.pi*T[m]*b/60)).sum()
    rms=20*np.log10(np.sqrt(np.mean(x[a*sr:(a+20)*sr]**2)))
    print(a,round(q[1],2),'phase s',round(-np.angle(z)/(2*np.pi)*60/b,3),'rms',round(rms,1))
