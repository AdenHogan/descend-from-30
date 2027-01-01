from PIL import Image,ImageDraw,ImageFilter,ImageChops
import sys
S='/tmp/claude-0/s/827288229082/scratchpad/'; R='/home/user/descend-from-30/'
g=Image.open(S+'ban_b.png').convert('RGB')
# the floor is 192 tall: the six rows over go to the dark of the slab
d=ImageDraw.Draw(g); d.rectangle((0,0,792,3),fill=(6,5,6)); d.rectangle((0,195,792,198),fill=(6,5,6))
g.paste(g.crop((428,44,446,74)),(404,44))
b=g.resize((3168,792),Image.NEAREST)
def dark(mask,k):
    global b; b=Image.composite(Image.new('RGB',b.size,(7,5,7)),b,mask.point(lambda v:int(v*k)))
m=Image.new('L',(792,198),0); ImageDraw.Draw(m).ellipse((395,-30,640,172),fill=255); dark(m.filter(ImageFilter.GaussianBlur(22)).resize(b.size,Image.BICUBIC),1.0)
v=Image.new('L',(792,198),255); ImageDraw.Draw(v).rectangle((26,8,766,190),fill=0); dark(v.filter(ImageFilter.GaussianBlur(20)).resize(b.size,Image.BICUBIC),.6)
sys.argv=['x',R+'docs/promo/raw']; sys.path.insert(0,R+'docs/promo'); from make_posts import logo; l=logo(); l=l.crop(l.getchannel('A').getbbox()); w=950; l=l.resize((w,round(l.height*w/l.width)),Image.LANCZOS)
b=b.convert('RGBA'); b.alpha_composite(l,(1500,34))
base=b
for src,w,out in (('mammoth_disc_clear',248,'df30_linkedin'),('mammoth_disc_name_clear',236,'df30_linkedin_name')):
    p=Image.open(S+'mam/final/'+src+'.png'); p=p.resize((w,round(p.height*w/p.width)),Image.LANCZOS)
    b=base.copy(); b.alpha_composite(p,(3168-w-26,28)); b.convert('RGB').save(S+'mam/final/'+out+'.png',optimize=True)
