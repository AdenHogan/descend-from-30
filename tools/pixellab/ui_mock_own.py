"""THE INTERFACE IN THE GAME'S OWN PIXELS (concept 7): portraits = the characters' own idle frames, injuries and the arc drawn by hand on one grid."""
import math,sys
import numpy as np
from PIL import Image
from mock2 import otext,icon,put,BG,outline
G='/home/user/descend-from-30/assets/players/'
WHO=('joe','vivianne','amina','alex');S=1.75;PX=6
INK=(18,14,20)
def native(n):
    b=Image.open(G+n+'_v2/idle.png').convert('RGBA');k=b.height;a=np.array(b.crop((0,0,k,k)));best=None
    N=int(k/S)
    for oy in np.arange(-1,1,.125):                 # the phase of the 1.75x blow-up, proved by blowing it up again
        for ox in np.arange(-1,1,.125):
            f=lambda o:np.clip(((np.arange(N)+.5)*S+o).astype(int),0,k-1)
            m=a[f(oy)][:,f(ox)];g=lambda o:np.clip(((np.arange(k)-o)/S).astype(int),0,N-1)
            e=(m[g(oy)][:,g(ox)]!=a).any(-1).sum()
            if best is None or e<best[0]: best=(e,m)
    m=best[1];ys,xs=np.nonzero(m[...,3]);print(n,'pixels that differ when blown up again:',best[0]);return m[ys.min():ys.max()+1,xs.min():xs.max()+1].copy()
def eyes(m):
    d=(m[...,3]>0)&(m[...,:3].max(-1)<12);ys,xs=np.nonzero(d[:20]);y0,y1=ys.min(),ys.max();c=sorted(set(xs));cut=[i for i in range(1,len(c)) if c[i]>c[i-1]+1][0]
    return y0,y1,c[0],c[cut-1],c[cut],c[-1]
BLOOD=(150,26,30);DARK=(98,16,24);BRU=(118,62,96);BRU2=(88,46,88);PLA=(226,190,140);BAN=(222,212,190);BAN2=(182,168,146)
def hurt(m,s):
    """s 0..5: healthy, hurt, injured, wounded, severely wounded, dying"""
    m=m.copy();y0,y1,a,b,c,d=eyes(m);skin=m[y1+1,b+1,:3].astype(int);H,W=m.shape[:2]
    top=int(np.nonzero(m[:,(b+c)//2,3])[0][0])
    def p(x,y,col):
        if 0<=y<H and 0<=x<W and m[y,x,3]: m[y,x,:3]=col
    def mix(x,y,col,t):
        if 0<=y<H and 0<=x<W and m[y,x,3]: m[y,x,:3]=(m[y,x,:3]*(1-t)+np.array(col)*t).astype(int)
    if s>=5:                                          # the colour goes out of the face
        z=y1+5;f=np.abs(m[:z,:,:3].astype(int)-skin).sum(-1)<70;f[:,:a-1]=False;f[:,d+2:]=False;f[:y0-1]=False
        m[:z][f,:3]=(m[:z][f,:3]*.72+np.array((150,158,150))*.28).astype(int)
    if s>=1: p(d,y1+2,BLOOD)
    if s>=2:
        for x in (a,b): mix(x,y1+1,BRU,.75)
        mix(a-1,y1,BRU,.6);p(d,y1+1,BLOOD);p(d-1,y1+2,DARK)
    if s==2 or s==3: p(b+1,y0-1,PLA);p(c,y0-1,PLA)
    if s>=3:
        p(b+1,y1+3,DARK);p(b+1,y1+4,BLOOD);p(d-1,y1+3,BLOOD);mix(a-1,y1+1,BRU2,.8)
        for x,y in((a,11),(a+1,12),(c,13)): p(x-1,y+y1-1,BLOOD)
    if s>=4:                                          # a bandage round the head, soaked over one eye
        r=y0-2 if y0-2>top else y0-1
        for x in range(W):
            if m[r,x,3]: p(x,r,BAN);p(x,r+1,BAN2 if (x+r)%3==0 else BAN) if r+1<y0 else None
        p(c,r,BLOOD);p(d,r,DARK);p(c,r+1,BLOOD) if r+1<y0 else None
        for x in (a,b): m[y0,x,:3]=(BRU2)                # that eye swollen to a line
    if s>=5:
        for x in (c,d): m[y0,x,:3]=(skin*.62).astype(int)   # the other nearly closed
        for y in range(y1+1,y1+5): p(c,y,BLOOD if y%2 else DARK)
        p(b+1,y1+5,BLOOD);p(b+1,y1+6,DARK);p(b,y1+7,BLOOD)
    return m
RAMP=[(196,44,40),(224,92,38),(240,152,44),(246,202,66),(196,208,70),(122,182,70),(70,146,74)]
def col(u):
    u=max(0,min(.999,u))*len(RAMP);return RAMP[int(u)]
def arc(v,R=9.6,T=3.9,a0=-205,a1=25):
    n=int(2*(R+T))+1;n+=n%2;o=np.zeros((n,n,4),'uint8')
    for y in range(n):
        for x in range(n):
            dx,dy=x+.5-n/2,y+.5-n/2;r=math.hypot(dx,dy);th=math.degrees(math.atan2(dy,dx));th-=360 if th>90 else 0;u=(th-a0)/(a1-a0)
            if not 0<=u<=1 : continue
            t=T*(.7+.3*math.sin(math.pi*min(1,u*1.1+.1)));k=(r-(R-t/2))/t
            if not 0<=k<1: continue
            j=((int(k*3)*5)%3-1)*.022                   # the bristles: each track of the brush ends at its own place
            if u>1+j-.022: continue
            c=np.array(col(u*1.02))
            c=c*(1.16 if k>.66 else .78 if k<.33 else 1.0)
            o[y,x]=(*np.clip(c,0,255).astype(int),255) if u+j<=v else (*(np.array(INK)*.85+c*.12).astype(int),190)
    k=np.pad(o[...,3]>0,1).astype(int);nb=k[:-2,1:-1]+k[2:,1:-1]+k[1:-1,:-2]+k[1:-1,2:];o[nb<2]=0      # no lone pixels off the edge
    return o
def up(a,k): i=Image.fromarray(a) if not isinstance(a,Image.Image) else a;return i.resize((i.width*k,i.height*k),0)
def av(m,v,rows=22,px=PX):
    y0,y1,a,b,c,d=eyes(ALL[0]) if m is None else eyes_of[id(m)]
    g=arc(v);h=g.shape[0]//2;cx,cy=CEN[id(m)];b_=m[:rows]
    ox=max(0,h-cx);oy=max(0,h-cy);W=max(ox+cx+h,ox+b_.shape[1]);Hh=oy+rows
    o=np.zeros((Hh+0,W,4),'uint8');gg=g[:Hh-(oy+cy-h)];o[oy+cy-h:oy+cy-h+gg.shape[0],ox+cx-h:ox+cx+h]=gg
    t=o[oy:oy+rows,ox:ox+b_.shape[1]];k=b_[...,3]>0;
    ring=np.zeros_like(k);                              # one dark pixel round the figure so it stands off the paint
    q=np.pad(k,1);q=q[:-2,1:-1]|q[2:,1:-1]|q[1:-1,:-2]|q[1:-1,2:];ring=q&~k;t[ring]=(*INK,255);t[k]=b_[k];t[k,3]=255
    return outline(up(o,px),t=2)
FIST=["..kkkkkkk..",".kaakaakaak",".kaakaakaak",".kbakbakbak","kkkkkkkaaak","kaaaaakaabk","kbaaaakaabk",".kkkkkaabbk","..kbbbbbbk.","...kaabbk..","...kaabbk.."]
HAND=["....kk.....",".kkkaak.kk.","kaakaakkaak","kaakaakkaak",".kaakaakaak",".kaaaaaaabk","kkkaaaaaabk","kaakaaaabbk",".kaaaaabbk.","..kaaabbk..","...kaabbk.."]
def hand(P,m,px):
    y0,y1,a,b,c,d=eyes_of[id(m)];s=m[y1+1,b+1,:3];C={'k':(*INK,255),'a':(*s,255),'b':(*(s*.72).astype(int),255),'.':(0,0,0,0)}
    return up(np.array([[C[x] for x in r] for r in P],'uint8'),px)
def key(o,x,y,ch,text):
    W=(232,220,190);D=(150,134,108);n=np.zeros((11,10,4),'uint8');n[:,:]=(*INK,255);n[1:8,1:9]=(*W,255);n[8:10,1:9]=(*D,255)
    for q in((0,0),(0,9),(10,0),(10,9)): n[q]=0
    k=up(n,4);put(o,k,x,y);otext(o,(x+20,y+18),ch,16,(40,32,34,255),True,'mm') if 0 else None
    from PIL import ImageDraw
    import mock2
    d=ImageDraw.Draw(o);d.fontmode='1';d.text((x+21,y+18),ch,font=mock2.font(16,True) if hasattr(mock2,'font') else None,fill=(40,32,34,255),anchor='mm')
    otext(o,(x+52,y+20),text,16,(255,246,222,255),True,'lm')
from ui_stages2 import stage,tint
raw=[native(n) for n in WHO];eyes_of={};CEN={};ALL=[]
for m in raw:
    L=[]
    for s in range(7):
        q,e=stage(m,s,eyes);eyes_of[id(q)]=e;L.append(q)
        if s==0:
            y0,y1,a,b,c,d=e;hd=q[:y1+3,:,3]>0;xs=np.nonzero(hd.any(0))[0];ty=int(np.nonzero(hd.any(1))[0][0]);cen=(max((b+c)//2-2,int(round((xs[0]+xs[-1]+1)/2))),(ty+y1+6)//2)
        CEN[id(q)]=cen                                  # the arc does not move with the head
    ALL.append(L)
def scene(who,s,v,grab=False,m=None):
    """no fist: the weapon says it - bright in hand, dim when it is put away"""
    o=BG.copy();m=ALL[who][s] if m is None else m;a=av(m,v);o.alpha_composite(a,(8,648-a.height));x=8+a.width+8
    w=icon('013').resize((56,56),0)
    if grab: q=np.array(w).astype(float);q[...,:3]*=.38;w=Image.fromarray(q.astype('uint8'))
    put(o,outline(w,t=2),x,648-68)
    A=np.array(Image.open('../cap/uiP/f000.png').convert('RGB')).astype(int);b0=np.array(BG.convert('RGB')).astype(int)
    mm=np.abs(A-b0).max(-1)>14;mm[:,:1060]=False;mm[:520]=False;mm[622:]=False;q=np.array(o);q[mm,:3]=A[mm];o=Image.fromarray(q);otext(o,(1104,634),'B',16,(255,246,222,255),True,'mm')
    for y,i,t in((12,'033','14'),(56,'037 - Scrap Bag','37')):
        c=outline(icon(i,.7),t=2);put(o,c,1056,y+(40-c.height)//2);otext(o,(1140,y+20),t,16,(255,246,222,255),True,'rm')
    key(o,590,190,'E','Enter 2401');return o
N=('Healthy','Hurt','Injured','Wounded','Severe','Dying','Dead')
def tinted(r,t): q=tint(ALL[r][4],t);eyes_of[id(q)]=eyes_of[id(ALL[r][4])];CEN[id(q)]=CEN[id(ALL[r][4])];KEEP.append(q);return q
KEEP=[]
if __name__=='__main__':
    o=Image.new('RGBA',(1560,900),(30,27,34,255));X=lambda c:220+c*205
    for c,t in enumerate(N): otext(o,(X(c),14),t,16,(246,200,60,255),True,'mm')
    otext(o,(X(5),34),'blinks red',16,(255,246,222,255),False,'mm')
    for r in range(4):
        otext(o,(8,130+r*214),WHO[r].title(),16,(255,246,222,255),True,'lm')
        for c in range(7):
            m=tinted(r,.62) if c==5 else ALL[r][c];a=av(m,(1,.84,.68,.5,.3,.12,0)[c]);put(o,a,X(c)-a.width//2,238+r*214-a.height)
    o.convert('RGB').save('it1.png')
    o=Image.new('RGBA',(1152,648+0));o.paste(scene(0,2,.74),(0,0));o.convert('RGB').save('it2.png')
    # the last seconds: blink, blink faster, the fall, then the dead picture and the fade
    F=[];D=[]
    def add(im,ms,f=0):
        im=im.convert('RGB').crop((0,428,460,648)).resize((920,440),0)
        if f: im=Image.blend(im,Image.new('RGB',im.size,(0,0,0)),f)
        F.append(im);D.append(ms)
    st=[scene(0,4,.12,m=tinted(0,t)) if t else scene(0,4,.12) for t in(0,.35,.72)]
    for k in range(5):
        add(st[0],520);add(st[1],70);add(st[2],260);add(st[1],70)
    dd=scene(0,6,0);add(dd,1500)
    for f in(.25,.5,.75,1): add(dd,140,f)
    D[-1]=900
    P=[f.quantize(128) for f in F];P[0].save('it3.gif',save_all=True,append_images=P[1:],duration=D,loop=0,optimize=False)
    o=Image.new('RGB',(1152,340))
    for i,g in enumerate((False,True)): o.paste(scene(0,0,.74,g).convert('RGB').crop((0,478,1152,648)),(0,i*170))
    o=o.crop((0,0,640,340)).convert('RGBA')
    for i,t in enumerate(('Fighting: weapon bright','Searching: put away')): otext(o,(270,i*170+126),t,16,(255,246,222,255),True,'lm')
    o.convert('RGB').save('it4.png')
