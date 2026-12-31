"""THE STAGES, SECOND TURN (owner): 0 clean | 1 a black eye | 2 the black eye and a cut that bleeds | 3 blood down half the face | 4 a white bandage, clothes clean | 5 = 4, and the picture blinks red (tint) | 6 dead"""
import numpy as np
from ui_stages import RED,DARK,PUR,PUR2,BAN,BAN2,INK
def tint(m,t):
    q=m.copy();q[...,:3]=(q[...,:3]*(1-t)+(q[...,:3].mean(-1,keepdims=True)*.45+70)*np.array((1.35,.12,.14))*t).clip(0,255).astype('uint8');return q
def stage(m0,s,E):
    y0,y1,a,b,c,d=E(m0);H,W=m0.shape[:2];pad=3;m=np.zeros((H+pad,W+2*pad,4),'uint8');m[pad:,pad:-pad]=m0
    y0+=pad;y1+=pad;a+=pad;b+=pad;c+=pad;d+=pad;H,W=m.shape[:2]
    skin=m[y1+1,b+1,:3].astype(float).copy();top=int(np.nonzero((m[...,3]>0).any(1))[0][0]);r=y1+1
    neck=next(y for y in range(y1+2,y1+9) if np.abs(m[y,b:c+1,:3].astype(float)-skin).sum(-1).max()>150 or y==y1+8)
    def p(x,y,col):
        if 0<=y<H and 0<=x<W and m[y,x,3]: m[y,x,:3]=[int(q) for q in col]
    def box(x0,u,x1,v,col):
        for y in range(u,v+1):
            for x in range(x0,x1+1): p(x,y,col)
    def face(t,col):
        q=m[top:neck,:,:3].astype(float);k=(np.abs(q-skin).sum(-1)<95)&(m[top:neck,:,3]>0);k[:,:a-1]=False;k[:,d+2:]=False
        q[k]=q[k]*(1-t)+np.array(col)*t;m[top:neck,:,:3]=q.astype('uint8')
    if s in(1,2):
        for x in range(a-1,b+2):
            for y in range(y0-1,y1+3):
                e=(x in(a-1,b+1))+(y in(y0-1,y1+2))
                if e<2: p(x,y,PUR2 if e else PUR)
        for x in(a,b): p(x,y1,INK)
    if s==2:                                          # a split brow over the other eye, and what runs from it
        for x,y in((c-1,y0-2),(c,y0-2),(d,y0-1),(d+1,y0-1),(d+1,y0),(d+1,y1),(d,r),(d,r+1)): p(x,y,RED)
        p(c-1,y0-2,DARK);p(d,r+2,DARK)
    if s==3:
        face(.15,(214,196,186))
        for x,u,v in((c-1,y0-2,y0-1),(c,y0-3,y0-1),(c,y1+1,y1+2),(d,y0-3,neck-1),(d+1,y0-2,neck-2)): box(x,u,x,v,RED)
        p(c,y0-3,DARK);p(d,y0-2,DARK);p(d,r+1,DARK);p(d+1,y0,DARK)
        box(a,y1+1,b,y1+1,PUR2);p(a-1,y1,PUR2);p(b+1,r+2,DARK);p(b+2,r+2,DARK)
        for y in range(neck,H):
            for x in range(c-1,d+2):
                if (x-c+1)+(y-neck)<5+(x%2): p(x,y,RED if (x+y)%4 else DARK)
    if s>=4:
        dead=s==6;face(.06 if not dead else .66,(212,204,190) if not dead else (150,158,150))
        x0,x1=a-3,d+1;q0=y0-3
        for y in range(q0,y0): box(x0,y,x1,y,BAN if y-q0!=1 else BAN2)
        box(a-1,y0,b,y1,BAN);p(a-1,y1,BAN2);p(b,y0,BAN2)
        sh=skin*.66 if not dead else (104,108,104)
        for x,y in((a-1,y1+1),(a,y1+1),(b,y1+1),(b+1,y0),(b+1,y1)): p(x,y,sh)      # its shadow on the face
        box(c,q0,d,y0-1,RED);p(c,y0-1,DARK);p(d,q0,BAN)        # the wound showing through: the only blood
        lid=skin*(.78 if not dead else .3)+(0 if not dead else np.array((150,158,150))*.42)
        box(c,y0,d,y0,lid)
        if y1-y0>1: box(c,y0+1,d,y0+1,lid)
        n=1
        if dead:
            box(c,y0,d,y1-1,lid);box(c,y1,d,y1,skin*.25)
            q=m[...,:3].astype(float);L=q.mean(-1,keepdims=True);m[...,:3]=(q*.34+L*.36).astype('uint8');n=3          # everything drained
        h=m[:neck].copy();o=m.copy();o[:neck]=0
        if dead: h2=np.zeros_like(h);h2[:,1:]=h[:,:-1];h2[y1+2:]=h[y1+2:];h=h2
        t=o[n:neck+n];k=h[...,3]>0;t[k]=h[k];m=o
    return m,(y0,y1,a,b,c,d)
