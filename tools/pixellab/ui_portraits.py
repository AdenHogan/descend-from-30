from ui_gen import *
from PIL import Image
G='/home/user/descend-from-30/assets/players/'
WHO=['joe','vivianne','amina','alex']
def sprite(n):
    m=Image.open(G+n+'_v2/idle.png').convert('RGBA');k=m.height
    f=m.crop((0,0,k,k)) if m.width%m.height==0 else m
    return f
if __name__=='__main__':
    for n in WHO:
        f=sprite(n);b=f.getbbox();print(n,f.size,b);f=f.crop((b[0]-2,b[1]-2,b[2]+2,b[3]+2));s=max(f.size);q=Image.new('RGBA',(s,s));q.paste(f,((s-f.width)//2,0));q=q.resize((s*3,s*3),0);q.save(f'out/{n}_in.png')
        for sz in ((64,128) if n=='joe' else (64,)):
            r=P.request('POST','/portrait-character-pro',{"direction":"character_to_portrait","image":P.to_b64(q),"view":"side","result_size":sz,"seed":7});json.dump(r,open(O+f'P_{n}{sz}.job.json','w'));print(r.get('background_job_id'),r.get('usage'))
