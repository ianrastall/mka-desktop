import json,subprocess,os,sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image,ImageDraw
S=json.load(open('shots.json')); F='D:/video/1926-a-page-of-madness.mkv'
os.makedirs('th',exist_ok=True)
J=[]
for s in S:
    if s['len']<.5 or s['sd']<4: continue
    k=1 if s['len']<4 else 2 if s['len']<10 else 3+int(s['len']//15)
    for q in range(k): J.append((s['i'],q,s['a']+s['len']*(q+.5)/k))
def one(j):
    p=f'th/{j[0]:04d}_{j[1]}.jpg'
    if not os.path.exists(p):
        subprocess.run(['ffmpeg','-v','error','-y','-threads','2','-ss',f'{j[2]:.3f}','-i',F,'-frames:v','1','-vf','crop=1440:1080,scale=256:192','-q:v','3',p])
with ThreadPoolExecutor(6) as e: list(e.map(one,J))
N=8;M=7
for z in range(0,len(J),N*M):
    im=Image.new('RGB',(N*256,M*208));d=ImageDraw.Draw(im)
    for k,j in enumerate(J[z:z+N*M]):
        p=f'th/{j[0]:04d}_{j[1]}.jpg'
        x,y=k%N*256,k//N*208
        if os.path.exists(p): im.paste(Image.open(p),(x,y+16))
        s=S[j[0]]; d.text((x+3,y+2),f"#{j[0]} {'abcdefghijk'[j[1]]} {s['a']:.0f}s len {s['len']} mo {s['mo']}",fill=(255,230,90))
    im.save(f'sheet{z//(N*M):02d}.jpg',quality=82)
print(len(J),'pictures',(len(J)+N*M-1)//(N*M),'sheets')
