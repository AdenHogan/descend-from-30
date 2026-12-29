from mock2 import *
import r7
E=Image.open('out/E2_0.png').convert('RGBA')
# a flat strip of the paint: red for the reserve, then the rest, bristle edges kept
def tex(n,t):
    r=E.crop((80,0,112,120)).resize((int(n*.2),120),0);q=E.crop((112,0,430,120)).resize((n-int(n*.2),120),0)
    a=np.array(r),np.array(q);m=np.concatenate(a,1);out=np.zeros((t,n,4),'uint8')
    for x in range(n):                                  # straighten: each column's own paint, edge to edge
        ys=np.nonzero(m[:,x,3])[0]
        if len(ys)<8: continue
        y0,y1=ys[0],ys[-1]
        for i in range(t): out[i,x]=m[int(y0+(y1-y0)*(i+.5)/t),x]
    return out
def ring(v,R=34,T=13,a0=-217,a1=37,seed=3):
    S=2*(R+T);n=int(math.radians(a1-a0)*R);tx=tex(n,T);rn=np.random.RandomState(seed);rag=rn.uniform(-2.5,2.5,T)
    lum=tx[...,:3].max(-1);o=np.zeros((S,S,4),'uint8')
    for y in range(S):
        for x in range(S):
            dx,dy=x+.5-S/2,y+.5-S/2;r=math.hypot(dx,dy);th=math.degrees(math.atan2(dy,dx))
            if th>90: th-=360
            u=(th-a0)/(a1-a0)
            if not 0<=u<1: continue
            thick=T*(.62+.38*math.sin(math.pi*min(1,u*1.15+.12)))        # a brush: thin where it lands, fat over the top, thin where it lifts
            q=(r-(R-thick/2))/thick
            if not 0<=q<1: continue
            k=int((1-q)*T);xi=int(u*n)
            if u>.93 and rn.randint(0,3)==0 : pass
            if u>.90 and (k*7)%5<2 and u>.90+.02*((k*3)%5): continue      # the dry end
            c=tx[k,xi]
            if not c[3]: continue
            if lum[k,xi]<95: c=np.array([*(np.array(ramp(max(.0,u-.05)) if u>.2 else RED)),255])*np.array([.8,.8,.8,1])
            o[y,x]=c if (xi+rag[k]<v*n) else (*(np.array(INK[:3])*.8+np.array(c[:3])*.10).astype(int),165)
    return o
def ringed(v,**k): return up(outline(Image.fromarray(ring(v,**k))),2)
def face(m): return up(m,2)
def avatar(v,m):
    """the ring's centre is the middle of the head; the shoulders stand in front of its two ends"""
    m=load_o(m);g=ringed(v);p=up(m,2);W=max(g.width,p.width);al=np.array(m)[...,3]>0
    top=int(np.nonzero(al.any(1))[0][0]);cy=(top+20)*2;up_=max(0,g.height//2-cy)
    o=Image.new('RGBA',(W,p.height+up_));o.alpha_composite(g.crop((0,0,g.width,min(g.height,o.height))),((W-g.width)//2,0));o.alpha_composite(p,((W-p.width)//2,up_));return o
def load_o(m): return m
def scene3(v,m,item=True):
    o=BG.copy();a=avatar(v,m);X=6;Y=648-a.height;o.alpha_composite(a,(X,Y))
    x=X+a.width+4;f=FIST.resize((FIST.width*2,FIST.height*2),0);bat=icon('013').resize((56,56),0)
    put(o,outline(bat,t=2),x,648-66);put(o,f,x+66,648-f.height-6)
    A=np.array(Image.open('../cap/uiP/f000.png').convert('RGB')).astype(int);b0=np.array(BG.convert('RGB')).astype(int)
    mm=np.abs(A-b0).max(-1)>14;mm[:,:1060]=False;mm[:520]=False;mm[622:]=False;q=np.array(o);q[mm,:3]=A[mm];o=Image.fromarray(q);otext(o,(1104,634),'B',16,(255,246,222,255),True,'mm')
    for y,i,t in((12,'033','14'),(56,'037 - Scrap Bag','37')):
        c=outline(icon(i,.7),t=2);put(o,c,1056,y+(40-c.height)//2);otext(o,(1140,y+20),t,16,(255,246,222,255),True,'rm')
    prompt(o,590,190,'E','Enter 2401');return o
if __name__=='__main__':
    F=r7.four();cap=Image.new('RGBA',(1152,40),(18,16,22,255))
    o=Image.new('RGBA',(1152,648+230),(30,27,34,255));o.paste(scene3(.72,F[0]),(0,0))
    for i,(v,t) in enumerate([(1,'Full'),(.6,'Tiring'),(.2,'Reserve only'),(.07,'Nearly out')]):
        a=avatar(v,F[0]);put(o,a,70+i*285,664);otext(o,(70+i*285+a.width//2,862),t,16,(255,246,222,255),False,'mm')
    o.convert('RGB').save('arc1.png')
    import os
    S3=[r7.load(f'S3_{i}') for i in range(4)] if os.path.exists('out/S3_3.png') else F
    S6=[r7.load(f'S6_{i}') for i in range(4)]
    o=Image.new('RGBA',(1152,690),(30,27,34,255))
    for r,(L,v,t) in enumerate(((F,1,'Healthy'),(S3,.55,'Injured'),(S6,.15,'Dying'))):
        otext(o,(24,120+r*226),t,16,(255,246,222,255),False,'lm')
        for c in range(4): put(o,avatar(v,L[c]),190+c*240,26+r*226)
    for c,n in enumerate(('Joe','Vivianne','Amina','Alex')): otext(o,(190+c*240+80,14),n,16,(246,200,60,255),True,'mm')
    o.convert('RGB').save('arc2.png')
