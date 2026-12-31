"""SIX STAGES YOU CAN TELL APART AT A GLANCE: each has ONE signature, a shape and a colour of its own.
0 clean | 1 a red gash | 2 a purple black eye + a pale plaster | 3 blood down half the face, hair on end | 4 white bandage over the head and an eye, head sinking | 5 grey, slumped, bandage soaked, eyes shut"""
import numpy as np
RED=(178,30,34);DARK=(112,16,24);PUR=(104,48,104);PUR2=(142,76,124);PLA=(252,240,220);PLA2=(204,140,96);PLA3=(222,196,160);BAN=(236,228,208);BAN2=(190,178,156);INK=(18,14,20)
def stage(m0,s,E):
    y0,y1,a,b,c,d=E(m0);H,W=m0.shape[:2];pad=3;m=np.zeros((H+pad,W+2*pad,4),'uint8');m[pad:,pad:-pad]=m0
    y0+=pad;y1+=pad;a+=pad;b+=pad;c+=pad;d+=pad;H,W=m.shape[:2]
    skin=m[y1+1,b+1,:3].astype(float).copy();al=m[...,3]>0;top=int(np.nonzero(al.any(1))[0][0]);chin=y1+4
    neck=next(y for y in range(y1+2,y1+9) if np.abs(m[y,b:c+1,:3].astype(float)-skin).sum(-1).max()>150 or y==y1+8)
    hair=m[top+1,(b+c)//2,:3].copy()
    def p(x,y,col,f=False):
        if 0<=y<H and 0<=x<W and (m[y,x,3] or f): m[y,x]=(*[int(q) for q in col],255)
    def box(x0,yy0,x1,yy1,col):
        for y in range(yy0,yy1+1):
            for x in range(x0,x1+1): p(x,y,col)
    def face(t,col):                                  # the skin's own colour drained toward another
        q=m[top:neck,:,:3].astype(float);k=(np.abs(q-skin).sum(-1)<95)&(m[top:neck,:,3]>0);k[:,:a-1]=False;k[:,d+2:]=False
        q[k]=q[k]*(1-t)+np.array(col)*t;m[top:neck,:,:3]=q.astype('uint8')
    r=y1+1
    if s==1:                                          # one long gash across the cheek
        for x,y in((d+1,r),(d,r),(d,r+1),(c,r+1),(c,r+2),(c-1,r+2)): p(x,y,RED)
        p(d+1,r-1,DARK);p(c-1,r+3,DARK) if r+3<neck else 0
        for x,y in((a-1,y0-3),(a,y0-3),(a,y0-2),(b,y0-2),(b+1,y0-2),(b+1,y0-1)): p(x,y,RED)     # and a scrape over the other brow
    if s==2:                                          # a black eye, and a plaster on the other cheek
        for x in range(a-1,b+2):
            for y in range(y0-1,y1+3):
                edge=(x in(a-1,b+1))+(y in(y0-1,y1+2))
                if edge<2: p(x,y,PUR2 if edge else PUR)
        for x in(a,b): p(x,y1,INK)
        for x,y,q in((c-2,y0-3,PLA),(c-1,y0-3,PLA),(c,y0-3,PLA),(d,y0-3,PLA),(c-2,y0-2,PLA3),(c-1,y0-2,PLA),(c,y0-2,PLA),(d,y0-2,PLA3)): p(x,y,q)
        for x,y in((d,r),(d,r+1),(c,r+2)): p(x,y,RED)
        p(d+1,r-1,RED);p(d+1,r,RED)
    if s==3:                                          # split at the hairline: blood down one side of the face and into the collar
        face(.15,(214,196,186))
        for x,u,v in((c-1,y0-2,y0-1),(c,y0-3,y0-1),(c,y1+1,y1+2),(d,y0-3,neck-1),(d+1,y0-2,neck-2)):
            for y in range(u,v+1): p(x,y,RED)
        p(c,y0-3,DARK);p(d,y0-2,DARK);p(d,r+1,DARK);p(d+1,y0,DARK)
        box(a,y1+1,b,y1+1,PUR2);p(a-1,y1,PUR2);p(b+1,r+2,DARK);p(b+2,r+2,DARK)      # sore eye, teeth gritted
        for y in range(neck,H):
            for x in range(c-1,d+2):
                if (x-c+1)+(y-neck)<5+(x%2): p(x,y,RED if (x+y)%4 else DARK)
    if s in(4,5):
        g=s==5
        face(.30 if not g else .62,(212,204,190) if not g else (176,186,160))
        x0,x1=a-3,d+1;q0=y0-3
        for y in range(q0,y0):                        # three turns round the brow, the hair still showing above
            for x in range(x0,x1+1):
                w=BAN if (y-q0)!=1 else BAN2
                if g: w=np.array(w)*.72
                if g and x>=a-1+(y-q0)%2: w=RED if (x+y)%4 else DARK
                p(x,y,w)
        w=BAN if not g else RED
        box(a-1,y0,b,y1,w);p(a-1,y1,BAN2 if not g else DARK);p(b,y0,BAN2 if not g else DARK)   # and one turn down over an eye
        
        if not g:
            box(c,q0,d,y0-1,RED);p(c,y0-1,DARK);p(d,q0,BAN)           # the wound showing through
            for x in(c,d): p(x,y0,skin*.78)                        # the eye left to them, half shut
            p(d,r,RED);p(d,r+1,RED);p(b+1,r+2,DARK);p(b+2,r+2,DARK);p(b+2,r+3,RED)
        else:
            q=skin*.22+np.array((176,186,160))*.42
            box(c,y0,d,y1,q);box(c,y1,d,y1,INK)                    # shut
            box(b+1,r+1,b+2,r+2,INK)                             # the mouth open
            box(d,r,d,neck-1,RED);p(d-1,neck-1,RED)            # one run of blood, and the face left clear
        for y in range(neck,H):                       # the clothes soaked from the collar down
            for x in range(W):
                if m[y,x,3] and (g or x>=b): m[y,x,:3]=(m[y,x,:3]*(.42 if g else .5)+np.array(DARK if g else RED)*(.5 if g else .5)).astype('uint8')
        if g:                                         # the colour gone out of everything else
            q=m[top:neck,:,:3].astype(float);k=np.abs(q-np.array(RED)).sum(-1)>30;k&=np.abs(q-np.array(DARK)).sum(-1)>30;L=q.mean(-1,keepdims=True)
            q[k]=(q*.62+L*.26)[k];m[top:neck,:,:3]=q.astype('uint8')
        n=1 if not g else 3                            # the head sinks into the shoulders
        h=m[:neck].copy();o=m.copy();o[:neck]=0;t=o[n:neck+n];k=h[...,3]>0
        if g: h2=np.zeros_like(h);h2[:, 1:]=h[:,:-1];h2[y1+2:]=h[y1+2:];h=h2;k=h[...,3]>0     # and falls to one side
        t[k]=h[k];m=o
    return m,(y0,y1,a,b,c,d)
