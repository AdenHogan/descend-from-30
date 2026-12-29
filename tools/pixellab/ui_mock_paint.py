# A record of how docs/ui_concepts/4_*.png were composed (round 74b); runs beside ui_mock.py (as mock.py) in the session it was made in.
from mock import *
import math
INK=(20,17,30,255)
def cut(k,b): 
    m=Image.open(f'out/{k}_0.png').convert('RGBA').crop(b); return m.crop(m.getbbox())
def small(m,w):
    h=round(m.height*w/m.width);a=np.array(m).astype(float);al=a[...,3:]/255
    pm=Image.fromarray((a[...,:3]*al).astype('uint8')).resize((w,h),Image.BOX);A=m.getchannel('A').resize((w,h),Image.BOX)
    p=np.array(pm).astype(float);q=np.array(A).astype(float)/255
    rgb=np.clip(p/np.maximum(q,.01)[...,None],0,255);o=Image.fromarray(np.dstack([rgb,np.where(q>.5,255,0)]).astype('uint8'))
    c=o.convert('RGB').quantize(18,kmeans=2,dither=0).convert('RGB');c.putalpha(o.getchannel('A'));return c
def outline(m,c=INK,t=1):
    w=Image.new('RGBA',(m.width+2*t,m.height+2*t));a=m.getchannel('A').point(lambda v:255 if v>120 else 0);s=Image.new('RGBA',m.size,c)
    for dx in range(-t,t+1):
        for dy in range(-t,t+1):
            if abs(dx)+abs(dy)<=t: w.paste(s,(dx+t,dy+t),a)
    w.alpha_composite(m,(t,t));return w
def otext(o,xy,s,n,c,b=False,anchor='la'):
    for dx in(-2,0,2):
        for dy in(-2,0,2,4): text(o,(xy[0]+dx,xy[1]+dy),s,n,INK,b,anchor)
    text(o,xy,s,n,c,b,anchor)
RNG=np.random.RandomState(4)
def spend(m,v,x0=0,x1=None,rag=5):
    p=np.array(m);H,W=p.shape[:2];x1=x1 or W;e=x0+(x1-x0)*v+np.repeat(RNG.randint(-rag,rag+1,H),1)
    if v>=1:e[:]=W+9
    for y in range(H):
        for x in range(max(0,int(e[y])),W):
            if p[y,x,3]: p[y,x]=(*(np.array(INK[:3])*.7+p[y,x,:3]*.10),150)
            
    return Image.fromarray(p)
_E=Image.open('out/E2_0.png').convert('RGBA')
def warp():
    r=_E.crop((78,0,112,120)).resize((84,120),0); q=_E.crop((112,0,466,120)).resize((330,120),0)
    m=Image.new('RGBA',(414,120));m.paste(r,(0,0));m.paste(q,(84,0));return m.crop(m.getbbox())
ST=small(warp(),190)
STK=np.ones((90,190))
for y in range(90):
    for _ in range(3):
        i=RNG.randint(0,185);STK[y,i:i+RNG.randint(14,46)]=RNG.choice([.80,.88,1.14,1.24])
def recol(m,f):
    p=np.array(m);H,W=p.shape[:2];L=p[...,:3].max(-1).astype(int)
    for y in range(H):
        for x in range(W):
            if p[y,x,3] and L[y,x]>95: p[y,x,:3]=np.clip(np.array(f(0))*STK[y,x],0,255)
    return Image.fromarray(p)
def pos(t):
    t=max(0,min(1,t))
    P=[(0,RED),(.24,RED),(.27,ORG),(.42,(250,168,50)),(.58,YEL),(.76,LIME),(.92,GREEN),(1,GREEN)]
    for (a,c),(b,d) in zip(P,P[1:]):
        if t<=b:u=(t-a)/(b-a);u=round(u*2)/2;return tuple(c[i]+(d[i]-c[i])*u for i in range(3))
def stroke(v): return up(spend(ST,v,10,184),2)
def stroke1(v): 
    c=RED if v<=.2 else ramp(min(1,.1+v));return up(spend(recol(ST,lambda t:c),v,10,184),2)
PR=[]
E3=Image.open('out/E3_0.png').convert('RGBA')
from scipy import ndimage as N
a=np.array(E3);w=(a[...,:3].min(-1)>215)&(a[...,3]>0);a[w]=(0,0,0,0)
base=Image.fromarray(a).crop((22,270//3,120,306//3))
def prints(v,n=11):
    src=cut('E3',(309,33,403,59)); 
    a=np.array(src).astype(float);lum=a[...,:3].max(-1);w=a[...,:3].min(-1)>200
    s=small(Image.fromarray(a.astype('uint8')),32)
    o=Image.new('RGBA',(n*17+22,34))
    for i in range(n):
        b=np.array(s).astype(float);L=b[...,:3].max(-1);dark=L<100;wh=(b[...,0]>190)&(b[...,2]>150)
        t=i/(n-1);c=np.array(RED if i<2 else ramp(.15+.85*t),float)
        k=np.where(wh,1.25,np.clip(L/215,.55,1.05))[...,None]
        q=np.clip(c*k,0,255);on=v*n>i+.3
        if not on:q=np.array([[INK[:3]]])*.7+q*.12
        b[...,:3]=np.where(dark[...,None],np.array(INK[:3]),q);b[...,3]=np.where(b[...,3]>0,255 if on else 150,0)
        im=Image.fromarray(b.astype('uint8'));im=im if i%2 else im.transpose(1)
        o.alpha_composite(im,(i*17,2 if i%2 else 17))
    return up(o,2)
def arc(v,R=52,T=17):
    S=2*(R+T+3);o=np.zeros((S,S,4),'uint8');src=np.array(small(cut('E2',(100,0,480,120)),190));H,W=src.shape[:2]
    tex=np.array(small(cut('E2',(130,30,470,115)),230));H,W=tex.shape[:2]
    a0,a1=math.radians(-172),math.radians(8)
    for y in range(S):
        for x in range(S):
            dx,dy=x-S/2,y-S/2;r=math.hypot(dx,dy);th=math.atan2(dy,dx)
            if th>math.radians(60):th-=2*math.pi
            u=(th-a0)/(a1-a0)
            if 0<=u<1:
                q=(r-(R-T/2))/T
                if 0<=q<1:
                    s=tex[int((1-q)*(H-1)),int(u*(W-1))]
                    if s[3]:o[y,x]=s if (u<v+RNG.uniform(-.012,.012)*1) else (*(np.array(INK[:3])*.7+s[:3]*.10).astype(int),150)
    return up(Image.fromarray(o),2)
def bust(w):
    m=Image.open(R+'Health_Bar/blond_man - 1 - Healthy.png').convert('RGBA');m=m.crop(m.getbbox());m=small(m,w);return up(outline(m),2)
D=Image.open('out/D2_0.png').convert('RGBA')
IC={n:D.crop((512*0+x0,y0,x0+x1,y0+42)) for n,x0,y0,x1 in [('hand',0,0,0)]} if 0 else {}
l,n=N.label(N.binary_dilation(np.array(D)[...,3]>40,iterations=2));bx=[(s[1].start,s[0].start,s[1].stop,s[0].stop) for s in N.find_objects(l)]
bx=[b for b in bx if b[2]-b[0]>20];top=sorted([b for b in bx if b[1]<bx[0][1]+30]);HAND,FIST,SHOE=[D.crop(b) for b in top[:3]]
KEY=crop('A2',(129,187,154,215))
def prompt(o,x,y,k,t):
    m=up(KEY,2).crop((2,4,48,52));o.alpha_composite(m,(x,y));text(o,(x+23,y+23),k,16,(60,46,40,255),True,'mm');otext(o,(x+58,y+24),t,16,(255,246,222,255),True,'lm')
def scene2(kind,v=.62):
    o=BG.copy()
    if kind=='arc':
        A=arc(v);b=bust(50);cx=14+A.width//2;o.alpha_composite(A,(10,648-A.height+42));o.alpha_composite(b,(10+(A.width-b.width)//2,648-b.height+4));x=A.width+6;y=590
    else:
        b=bust(56);g=stroke(v) if kind=='stroke' else stroke1(v) if kind=='one' else prints(v)
        o.alpha_composite(g,(b.width-16 if kind!='prints' else b.width+6,644-g.height-(0 if kind!='prints' else 4)));o.alpha_composite(b,(6,648-b.height+4));x=b.width+16;y=644-g.height-52
    f=up(FIST,2) if 0 else FIST.resize((FIST.width*2,FIST.height*2),0);h=dim(HAND.resize((HAND.width*2,HAND.height*2),0))
    f=f.resize((f.width*3//4,f.height*3//4),0) if 0 else f
    bat=icon('013').resize((56,56),0);put(o,outline(bat,t=2),x,y);put(o,f,x+70,y-6)
    a=np.array(Image.open('../cap/uiP/f000.png').convert('RGB')).astype(int);b0=np.array(BG.convert('RGB')).astype(int)
    m=np.abs(a-b0).max(-1)>14;m[:,:1060]=False;m[:520]=False;m[622:]=False;q=np.array(o);q[m,:3]=a[m];o=Image.fromarray(q);otext(o,(1104,634),'B',16,(255,246,222,255),True,'mm')
    for y,i,t in((12,'033','14'),(56,'037 - Scrap Bag','37')):
        c=outline(icon(i,.7),t=2);put(o,c,1056,y+(40-c.height)//2);otext(o,(1140,y+20),t,16,(255,246,222,255),True,'rm')
    prompt(o,590,190,'E','Enter 2401')
    return o
def underline(w):
    m=small(cut('E2',(130,30,470,115)),w//2);a=np.array(m);a[a[...,3]>0,:3]=YEL;m=Image.fromarray(a).resize((w,8),0);return m
def strip2(kind):
    o=Image.new('RGBA',(1152,300),(30,27,34,255))
    for n,(v,t) in enumerate([(1,'Full'),(.5,'Half'),(.2,'Reserve only'),(.07,'Nearly out')]):
        g={'stroke':stroke,'prints':prints,'arc':arc,'one':stroke1}[kind](v)
        if kind=='arc': put(o,g.crop((0,0,g.width,g.height*6//10)),16+n*158,70);text(o,(16+n*158+g.width//2,200),t,16,(236,228,208,255),False,'mm')
        else: put(o,g,16,8+n*72+(66-g.height)//2);text(o,(16+396,8+n*72+34),t,16,(236,228,208,255),False,'lm')
    cx=800;otext(o,(cx,130),'Walk them home',16,(255,246,222,255),True,'mm');u=underline(230);put(o,u,cx-115,146)
    ic=outline(icon('013',1.8),t=2);put(o,ic,1030-ic.width//2,60);otext(o,(1030,186),'Cricket Bat',16,(255,246,222,255),True,'mm')
    for i in range(3): put(o,outline(Image.new('RGBA',(14,10),RED+(255,)),t=2),998+i*22,206)
    return o
if __name__=='__main__':
    for n,(k,t) in enumerate([('stroke','A. Paint stroke: red to green along its length'),('one','B. Paint stroke: one colour that turns as you tire')]):
        o=Image.new('RGBA',(1152,988),(18,16,22,255));text(o,(16,20),t,16,(246,232,200,255),True,'lm');o.paste(scene2(k),(0,40));o.paste(strip2(k),(0,688));o.convert('RGB').save(f'mock2_{"AB"[n]}.png')
    o=Image.new('RGB',(2304,988))
    for i,n in enumerate('AB'):o.paste(Image.open(f'mock2_{n}.png'),(i%2*1152,i//2*988))
    o.resize((2304,988)).save('mock2_all.png')
