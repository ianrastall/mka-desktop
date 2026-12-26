import json,subprocess,os,shutil
from concurrent.futures import ThreadPoolExecutor
E=json.load(open('edl.json'));R=24000/1001;F='D:/video/1926-a-page-of-madness.mkv'
os.makedirs('cl',exist_ok=True)
def one(e):
    a,n,f=e;p=f'cl/{f}_{n}.mkv'
    if os.path.exists(p): return p
    ss=max(0,(f-.5)/R)
    subprocess.run(['ffmpeg','-v','error','-y','-threads','2','-ss',f'{ss:.5f}','-i',F,'-an','-sn','-frames:v',str(n),'-c:v','libx264','-threads','3','-preset','ultrafast','-qp','6','-pix_fmt','yuv420p','-f','matroska',p+'.t'],check=True)
    c=subprocess.run(['ffprobe','-v','error','-count_packets','-show_entries','stream=nb_read_packets','-of','csv=p=0',p+'.t'],capture_output=True,text=True).stdout.strip().strip(',')
    assert int(c)==n,(e,c)
    os.replace(p+'.t',p);return p
with ThreadPoolExecutor(5) as x: L=list(x.map(one,E))
open('list.txt','w').write(''.join(f"file '{p}'\n" for p in L))
print(len(L),'clips ready')
