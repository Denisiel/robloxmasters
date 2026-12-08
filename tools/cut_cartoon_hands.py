from pathlib import Path
from PIL import Image,ImageOps
import json,shutil
root=Path(__file__).resolve().parents[1]
out=root/'assets/sprites/hands'
# Previous version already backed up

im=Image.open(out/'cartoon-sheet.png').convert('RGBA');w,h=im.size
from collections import deque
alpha=im.getchannel('A'); data=bytearray(alpha.tobytes());seen=bytearray(w*h)
for start in range(w*h):
 if seen[start] or data[start]<16: continue
 q=deque([start]); seen[start]=1;component=[]
 while q:
  k=q.popleft();component.append(k);x,y=k%w,k//w
  for nx,ny in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
   if 0<=nx<w and 0<=ny<h:
    n=ny*w+nx
    if not seen[n] and data[n]>=16: seen[n]=1;q.append(n)
 if len(component)<200:
  for k in component:data[k]=0
for k in range(w*h):
 if data[k]<16:data[k]=0
alpha.frombytes(bytes(data));im.putalpha(alpha)
sizes={}
for i in range(14):
 x,y=i%4,i//4
 crop=im.crop((round(x*w/4),round(y*h/4),round((x+1)*w/4),round((y+1)*h/4)))
 box=crop.getchannel('A').getbbox();assert box
 assert box[0]>0 and box[1]>0 and box[2]<crop.width and box[3]<crop.height,(i+1,box,crop.size)
 crop=ImageOps.expand(crop.crop(box),border=2,fill=(0,0,0,0))
 crop.save(out/f'Pose{i+1:02}.png')
 if i+1 in (9,10,11):
  crop.save(out/f'Hand{i+1}_Left.png');ImageOps.mirror(crop).save(out/f'Hand{i+1}_Right.png')
  sizes[f'Hand{i+1}']={'x':crop.width,'y':crop.height}
(out/'pixel-sizes.json').write_text(json.dumps(sizes,indent=2))
print(sizes)
