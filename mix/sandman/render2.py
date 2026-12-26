import json,subprocess,os
from concurrent.futures import ThreadPoolExecutor
E=json.load(open('edl.json'));R=24000/1001;F='D:/video/1926-a-page-of-madness.mkv'
os.makedirs('cl',exist_ok=True)
def even(v): return int(round(v/2))*2
def one(e):
    a,n,f,z=e
    if f<0: p=f'cl/black_{n}.mkv'; src=['-f','lavfi','-i','color=black:s=1920x1080:r=24000/1001']; vf=[]
    else:
        p=f'cl/{f}_{n}'+(''.join(f'_{v}' for v in z) if z else '')+'.mkv'; src=['-threads','2','-ss',f'{max(0,(f-.5)/R):.5f}','-i',F]; vf=[]
        if z:
            k,cx,cy=z;w,h=even(1402/k),even(1080/k)
            x=min(max(even(259+cx*1402-w/2),260),1660-w);y=min(max(even(cy*1080-h/2),0),1080-h)
            vf=['-vf',f'crop={w}:{h}:{x}:{y},scale=1402:1080:flags=lanczos,pad=1920:1080:259:0']
    if os.path.exists(p): return p
    subprocess.run(['ffmpeg','-v','error','-y',*src,'-an','-sn',*vf,'-frames:v',str(n),'-c:v','libx264','-threads','3','-preset','ultrafast','-qp','6','-pix_fmt','yuv420p','-f','matroska',p+'.t'],check=True)
    c=subprocess.run(['ffprobe','-v','error','-count_packets','-show_entries','stream=nb_read_packets','-of','csv=p=0',p+'.t'],capture_output=True,text=True).stdout.strip().strip(',')
    assert int(c)==n,(e,c);os.replace(p+'.t',p);return p
with ThreadPoolExecutor(5) as x: L=list(x.map(one,E))
open('list.txt','w').write(''.join(f"file '{p}'\n" for p in L));print(len(L),'clips ready')
