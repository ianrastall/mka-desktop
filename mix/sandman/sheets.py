import json,subprocess
import numpy as np
from PIL import Image,ImageDraw
E=json.load(open('edl.json'));R=24000/1001
r=subprocess.run(['ffmpeg','-v','error','-i','small.mp4','-f','rawvideo','-pix_fmt','gray','-'],capture_output=True).stdout
g=np.frombuffer(r,np.uint8).reshape(-1,180,240);print(len(g))
np.save('small.npy',g)
N=8;M=8
for z in range(0,len(E),N*M):
    im=Image.new('L',(N*240,M*196));d=ImageDraw.Draw(im)
    for k,(a,n,f,*_) in enumerate(E[z:z+N*M]):
        x,y=k%N*240,k//N*196
        im.paste(Image.fromarray(g[a+n//2]),(x,y+14));d.text((x+3,y+1),f'{z+k}  {a/R:.1f}s  {n/R:.2f}  film {f/R:.1f}',fill=255)
    im.save(f'cut{z//(N*M)}.jpg',quality=84)
