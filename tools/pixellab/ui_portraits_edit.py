from ui_gen import *
from PIL import Image
import sys
def load(n):
    m=Image.open(f'out/{n}.png').convert('RGBA');px=m.load()
    for y in range(60,64):
        w=[x for x in range(64) if px[x,y][3] and min(px[x,y][:3])>235]
        if len(w)>20:
            for x in range(64): px[x,y]=px[x,y-1]
    return m
def edit(name,ims,desc,seed):
    r=P.request('POST','/edit-images-v2',{"method":"edit_with_text","edit_images":[{"image":P.to_b64(i),"width":64,"height":64} for i in ims],"image_size":{"width":64,"height":64},"description":desc,"seed":seed,"no_background":True})
    json.dump(r,open(O+name+'.job.json','w'));print(name,r.get('background_job_id'))
if __name__=='__main__':
    j=load('P_joe64_0')
    for s in (3,8): edit(f'J{s}',[j],"Give this man short neat blond hair: brushed to one side above the forehead, no strands over the eyes, ears visible, short at the sides, one small tuft at the back. Firm adult jaw, about thirty years old, calm tired look. Keep the olive jacket, brown shirt, colours, outline and pixel size exactly the same.",s)
