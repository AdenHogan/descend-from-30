# A record of how docs/ui_concepts/*.png were composed (round 74): the crops and channels of each kit. Paths are the session's own.
from PIL import Image,ImageDraw,ImageFont
import numpy as np
R='/home/user/descend-from-30/assets/'
BG=Image.open('../cap/uiB/f000.png').convert('RGBA')
OLD=Image.open('../cap/ui1/f000.png').convert('RGBA')
def font(n,b=False): 
    return ImageFont.truetype(R+'fonts/PixelOperator8%s.ttf'%('-Bold' if b else ''),n)
def text(im,xy,s,n,c,b=False,anchor='la'):
    t=Image.new('L',im.size,0);d=ImageDraw.Draw(t);d.fontmode='1';d.text(xy,s,255,font=font(n,b),anchor=anchor)
    im.paste(Image.new('RGBA',im.size,c),(0,0),t)
def up(m,k): return m.resize((m.width*k,m.height*k),0)
def crop(k,b): return Image.open(f'out/{k}_0.png').convert('RGBA').crop(b)
def shorten(m,x0,cut): # remove `cut` columns after x0
    o=Image.new('RGBA',(m.width-cut,m.height)); o.paste(m.crop((0,0,x0,m.height)),(0,0)); o.paste(m.crop((x0+cut,0,m.width,m.height)),(x0,0)); return o
def icon(i,s=1): 
    m=Image.open(R+f'Items/{i}.png').convert('RGBA'); return m.resize((int(m.width*s),int(m.height*s)),0)
def portrait(w,h):
    m=Image.open(R+'Health_Bar/blond_man - 1 - Healthy.png').convert('RGBA'); m=m.crop(m.getbbox())
    s=max(w/m.width,(h-2)/m.height)*0.98; m=m.resize((round(m.width*s),round(m.height*s)),Image.BOX)
    a=np.array(m);a[...,3]=np.where(a[...,3]>120,255,0);m=Image.fromarray(a)
    o=Image.new('RGBA',(w,h)); o.paste(m,((w-m.width)//2,h-m.height if m.height<h else 2),m); return o
def shade(px,x0,x1,y0,y1,c):
    c=np.array(c,float)
    for y in range(y0,y1):
        f=1.32 if y==y0 else 1.12 if y==y0+1 else .72 if y==y1-1 else 1
        px[y,x0:x1,:3]=np.clip(c*f+(18 if y==y0 else 0),0,255); px[y,x0:x1,3]=255
GREEN,LIME,YEL,ORG,RED=(74,190,92),(150,206,70),(246,200,60),(240,136,48),(226,62,54)
def ramp(t):
    P=[(0,RED),(.2,ORG),(.45,YEL),(.7,LIME),(1,GREEN)]
    for (a,c),(b,d) in zip(P,P[1:]):
        if t<=b: u=(t-a)/(b-a); return tuple(c[i]+(d[i]-c[i])*u for i in range(3))
    return GREEN
def fill(m,ch,v,style,cells=10,res=.2):
    """ch = channel x0,y0,x1,y1 (native)"""
    p=np.array(m);x0,y0,x1,y1=ch;W=x1-x0;edges=[0,res/2,res]+[res+(1-res)*(i+1)/cells for i in range(cells)]
    for n,(a,b) in enumerate(zip(edges,edges[1:])):
        xa,xb=x0+round(W*a),x0+round(W*b)
        gap=1
        c=ramp((a+b)/2) if style=='rainbow' else (ramp(v) if n>1 else RED if v<=res else ORG)
        end=min(xb-gap,x0+round(W*v))
        if n==1: end=min(end,xb-gap)
        if end>xa: shade(p,xa,end,y0,y1,c)
        ghost=np.array(c)*.24
        s=max(xa,end)
        if xb-gap>s: p[y0:y1,s:xb-gap,:3]=ghost; p[y0:y1,s:xb-gap,3]=255
    return Image.fromarray(p)
def lamps(m,v,x0=4,step=17.2,n=11):
    p=np.array(m).astype(float)
    for i in range(n):
        lit=v*n>i+.3
        if not lit:
            a,b=int(x0+i*step),int(x0+(i+1)*step); q=p[7:25,a:b,:3]; sat=q.max(-1)-q.min(-1)
            q[sat>60]*=.28
    return Image.fromarray(p.astype('uint8'))
KIT={
'A':dict(k='A2',s=2,por=(129,96,178,157),pw=(8,8,41,54),bar=(182,96,383,134),cut=(120,28),ch=(39,11,166,25),slot=(185,137,223,175),hand=(232,138,266,173),fist=(273,138,307,173),cnt=(316,138,383,164),tag=(129,187,249,215),card=(295,178,383,287),msg=(129,222,287,287),ink=(250,236,200,255),st='level',title='1. Door fittings: enamel and brass'),
'B':dict(k='B2',s=3,por=(170,128,209,180),pw=(7,8,32,36),bar=(210,128,342,153),cut=(80,20),ch=(23,8,102,17),slot=(210,153,239,184),hand=(241,153,265,180),fist=(267,153,291,180),cnt=(296,156,340,174),tag=(170,188,269,208),card=(281,180,342,257),msg=(170,209,278,256),ink=(58,36,28,255),st='rainbow',title='2. Paper scraps: wallpaper, tape and plasters'),
'C':dict(k='C2',s=2,por=(129,97,178,157),pw=(6,6,42,53),bar=(185,101,382,131),cut=None,ch=None,slot=(185,139,221,175),hand=(231,139,265,173),fist=(272,139,306,173),cnt=(315,139,382,165),tag=(129,187,249,215),card=(294,179,382,287),msg=(129,223,287,287),ink=(240,238,226,255),st='lamps',title='3. Lift panel: every lit button is one shove'),
}
def bar(K,v):
    m=crop(K['k'],K['bar'])
    if K['cut']: m=shorten(m,*K['cut'])
    if K['k']=='B2': pass
    m=lamps(m,v) if K['st']=='lamps' else fill(m,K['ch'],v,K['st'])
    return up(m,K['s'])
def put(o,m,x,y): o.alpha_composite(m,(int(x),int(y)))
def dim(m): a=np.array(m).astype(float);a[...,:3]*=.45;return Image.fromarray(a.astype('uint8'))
def framed(K):
    m=crop(K['k'],K['por']);x0,y0,x1,y1=K['pw'];p=portrait((x1-x0)*K['s'],(y1-y0)*K['s']);m=up(m,K['s'])
    top=m.copy(); put(m,p,x0*K['s'],y0*K['s']); return m
def hud(o,K,v,combat=True):
    s=K['s'];p=framed(K);b=bar(K,v)
    put(o,p,8,640-p.height)
    x=8+p.width+(4 if s==2 else 0);put(o,b,x,644-b.height)
    y=644-b.height
    act,oth=(K['fist'],K['hand']) if combat else (K['hand'],K['fist'])
    a,c=up(crop(K['k'],act),s),up(crop(K['k'],oth),s)
    f,h=(a,dim(c)) if combat else (dim(c),a)
    sl=up(crop(K['k'],K['slot']),s); ic=icon('013',max(1,1) if s==2 else 1).resize((48,48),0)
    put(sl,ic,(sl.width-48)//2,(sl.height-48)//2)
    put(o,sl,x+6,y-sl.height+2);put(o,h,x+16+sl.width,y-h.height);put(o,f,x+22+sl.width+h.width,y-f.height)
def tag(o,K,x,y,key,t):
    m=up(crop(K['k'],K['tag']),K['s']);s=K['s'];kx=(17 if s==2 else 9)*s//1; ky=m.height//2
    if s==2: kx=24
    else: kx=27
    text(m,(kx,ky+1 if s==2 else ky-1),key,16,(40,34,44,255),True,'mm')
    text(m,(60 if s==2 else 64,ky if s==2 else ky-1),t,16,K['ink'],False,'lm');put(o,m,x,y)
def counter(o,K,y,i,t):
    m=up(crop(K['k'],K['cnt']),K['s']); ic=icon(i,.6); put(m,ic,12,(m.height-ic.height)//2); 
    text(m,(m.width-18,m.height//2),t,16,K['ink'],True,'rm'); put(o,m,1144-m.width,y); return m.height
def card(K):
    m=up(crop(K['k'],K['card']),K['s']);cx=m.width//2+(2 if K['s']==3 else 0);top=26 if K['s']==2 else 54
    if K['s']==3: d=ImageDraw.Draw(m)
    b=K['s']==3;ic=icon('013',1.2 if b else 1.5);put(m,ic,cx-ic.width//2,top-4 if b else top+4)
    c=(246,238,216,255);y=top+(76 if b else 96)
    text(m,(cx,y),'Cricket',16,c,False,'mm');text(m,(cx,y+18),'Bat',16,c,False,'mm')
    for n,(col) in enumerate([RED,RED,RED]): ImageDraw.Draw(m).rectangle([cx-30+n*22,y+34,cx-14+n*22,y+42],fill=col+(255,),outline=(20,18,24,255))
    return m
def msg(K):
    m=up(crop(K['k'],K['msg']),K['s']);cx=m.width//2
    text(m,(cx,m.height//2-14),'QUEST',8 if False else 16,(246,200,60,255),True,'mm');text(m,(cx,m.height//2+12),'Walk them home',16,(246,238,216,255),False,'mm');return m
def scene(K,v=.62):
    o=BG.copy();hud(o,K,v);h=counter(o,K,8,'033','14');counter(o,K,12+h,'037 - Scrap Bag','37')
    tag(o,K,640,196,'E','Enter 2401')
    a=np.array(Image.open('../cap/uiP/f000.png').convert('RGB')).astype(int);b=np.array(BG.convert('RGB')).astype(int)
    m=np.abs(a-b).max(-1)>14; m[:,:1060]=False; m[:520]=False; m[622:]=False
    q=np.array(o); q[m,:3]=a[m]; o=Image.fromarray(q); text(o,(1104,636),'B',16,(246,232,200,255),True,'mm')
    return o
def strip(K):
    o=Image.new('RGBA',(1152,300),(30,27,34,255))
    for n,(v,t) in enumerate([(1,'Full'),(.5,'Half'),(.2,'Reserve only'),(.06,'Nearly out')]):
        x,y=16+(n%2)*330 if False else 16, 8+n*72
        b=bar(K,v);put(o,b,16,y+(66-b.height)//2);text(o,(16+b.width+14,y+34),t,16,(236,228,208,255),False,'lm')
    c=card(K);put(o,c,1136-c.width,(300-c.height)//2);m=msg(K);put(o,m,1120-c.width-m.width,(300-m.height)//2)
    return o
if __name__=='__main__':
    for n,K in KIT.items():
        o=Image.new('RGBA',(1152,648+300+40),(18,16,22,255));text(o,(16,20),K['title'],16,(246,232,200,255),True,'lm')
        o.paste(scene(K),(0,40));o.paste(strip(K),(0,688));o.convert('RGB').save(f'mock_{n}.png')
