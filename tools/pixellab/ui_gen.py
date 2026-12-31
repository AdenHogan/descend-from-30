import sys,json,os,time
sys.path.insert(0,'/home/user/descend-from-30/tools/pixellab')
import pixellab_client as P
O=os.path.dirname(os.path.abspath(__file__))+'/out/'
os.makedirs(O,exist_ok=True)
def ui(name,desc,w,h,pal=None,seed=1,concept=None):
    b={"description":desc,"image_size":{"width":w,"height":h},"no_background":True,"seed":seed}
    if pal:b["color_palette"]=pal
    if concept:
        from PIL import Image
        im=Image.open(concept); b["concept_image"]={"image":P.to_b64(im),"size":{"width":im.width,"height":im.height}}
    j=P.request("POST","/generate-ui-v2",b); json.dump(j,open(O+name+'.job.json','w')); return j.get("background_job_id") or j
def wait(name,t=105):
    j=json.load(open(O+name+'.job.json'));i=j["background_job_id"];e=time.time()+t
    while time.time()<e:
        r=P.request("GET","/background-jobs/"+i)
        if r["status"]=="completed":
            L=r["last_response"]; ims=L.get("images") or [L.get("image")]
            for k,m in enumerate(ims): P.from_b64(m).save(O+f'{name}_{k}.png')
            print(name,len(ims),r.get("usage") or L.get("usage"),P.from_b64(ims[0]).size);return
        if r["status"]=="failed":print(name,json.dumps(r)[:400]);return
        time.sleep(4)
    print(name,'still',r["status"])
