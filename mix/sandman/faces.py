import json,subprocess,os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image,ImageDraw
S=json.load(open('shots.json'));F='D:/video/1926-a-page-of-madness.mkv'
C=[100,102,104,106,108,112,120,122,126,128,136,139,149,152,154,161,163,165,190,192,212,222,226,228,230,232,246,248,249,263,301,303,308,309,314,319,321,324,327,328,330,334,335,337,349,358,359,360,361,363,369,396,398,429,440,501,502,521,523,538,540,542,543,562,570,598,602,606,608,609,610,611,613,614,615,618,619,621,623,624,626,627,628,633,636,638,639,641,643,649,650,655,656,658,659,660,661,666,669,672,674,681,688,690,692,697,699,727,730,737,741,742]
os.makedirs('fs',exist_ok=True)
def one(i):
    s=S[i];step=.5 if s['len']<8 else .8
    p=f'fs/{i}_%02d.jpg'
    subprocess.run(['ffmpeg','-v','error','-y','-threads','2','-ss',f"{s['a']+.15:.3f}",'-t',f"{max(.3,s['len']-.25):.3f}",'-i',F,'-vf',f'fps=1/{step}:round=up:start_time=0,crop=1440:1080,scale=192:144','-q:v','3',p])
    return [(i,k,s['a']+.15+k*step) for k in range(60) if os.path.exists(p%(k+1))]
with ThreadPoolExecutor(6) as e: J=[x for l in e.map(one,C) for x in l]
N,M=10,9
for z in range(0,len(J),N*M):
    im=Image.new('RGB',(N*192,M*158));d=ImageDraw.Draw(im)
    for q,(i,k,t) in enumerate(J[z:z+N*M]):
        x,y=q%N*192,q//N*158;im.paste(Image.open(f'fs/{i}_{k+1:02d}.jpg'),(x,y+14));d.text((x+2,y+1),f'#{i} {t:.1f}',fill=(255,230,90))
    im.save(f'face{z//(N*M)}.jpg',quality=84)
print(len(J),(len(J)+N*M-1)//(N*M))
