import subprocess,json,numpy as np
from scipy.signal import correlate
O='../../Enter-Sandman-2.mp4';R=24000/1001
print(subprocess.run(['ffprobe','-v','error','-show_entries','stream=codec_name,width,height,r_frame_rate,nb_frames,start_time,duration:format=duration','-of','compact',O],capture_output=True,text=True).stdout)
def au(p,ss): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-ss',str(ss),'-t','4','-i',p,'-map','0:a','-ac','1','-ar','48000','-f','f32le','-'],capture_output=True).stdout,'<f4')
for s in (2,60,140,205,285):
    a,b=au(O,s),au('D:/video/enter-sandman-13.wav',s);n=min(len(a),len(b));c=correlate(a[:n],b[:n],'full',method='fft');print(s,'s: sound off by',(c.argmax()-n+1)/48,'ms, likeness',round(float(np.corrcoef(a[:n],b[:n])[0,1]),4))
r=subprocess.run(['ffmpeg','-v','error','-threads','6','-i',O,'-vf','crop=1440:1080,scale=60:45:flags=area','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','gray','-'],capture_output=True).stdout
g=np.frombuffer(r,np.uint8).reshape(-1,45,60).astype(int);s=np.load('small.npy')[:,::4,::4].astype(int)[:, :45,:60];print('pictures decoded',len(g))
d=np.abs(np.diff(g,axis=0)).mean((1,2));E=json.load(open('edl.json'))
T=np.load('beats.npy');off=[];weak=0
for a,n,f,*_ in E[1:]:
    w=range(max(1,a-3),a+4);k=max(w,key=lambda i:d[i-1])
    if d[k-1]<5: weak+=1;continue
    off.append((k-a))
print('cuts seen',len(off),'soft',weak,'not on the planned picture',sum(o!=0 for o in off))
print('furthest cut from its beat, ms',round(max(min(abs(T-a/R)) for a,n,f,*_ in E[1:])*1000,1))
