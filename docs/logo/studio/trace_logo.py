import numpy as np
from PIL import Image
from scipy import ndimage as nd
K=8; SIG=0.30; CORNER=62
im=np.asarray(Image.open('disc.png').convert('RGB')).astype(float)
lum=im.mean(2)
up=nd.zoom(lum,K,order=3,mode='nearest',grid_mode=True)   # pixel centres kept
up=nd.gaussian_filter(up,K*0.42)
H,W=up.shape
# ring: fit centre + radii from the dark band along many rays (in source px)
def ray(cx,cy,a):
    r=np.arange(150,205,0.1); x=(cx+r*np.cos(a))*K-.5; y=(cy+r*np.sin(a))*K-.5
    v=nd.map_coordinates(up,[y,x],order=1,mode='nearest'); return r,v
cx,cy=197.,197.
for it in range(6):
    P=[];In=[];Out=[]
    for a in np.linspace(0,2*np.pi,720,endpoint=False):
        r,v=ray(cx,cy,a); s=(r>165)&(r<192); d=s&(v<140)
        if d.sum()<5: continue
        q=r[d]; q=q[q>q.max()-9]; m=(q.min()+q.max())/2
        P.append((cx+m*np.cos(a),cy+m*np.sin(a))); In.append(q.min()); Out.append(q.max())
    P=np.array(P); A=np.c_[2*P,np.ones(len(P))]; b=(P**2).sum(1); s=np.linalg.lstsq(A,b,rcond=None)[0]; cx,cy=s[0],s[1]; R=np.sqrt(s[2]+cx*cx+cy*cy)
ri,ro=np.median(In),np.median(Out); print('ring',cx,cy,R,ri,ro)
# ground line rows
col=up[int(285*K):int(300*K),int(310*K):int(330*K)].mean(1); rows=np.where(col<140)[0]; gy0=285+rows.min()/K; gy1=285+rows.max()/K; print('line',gy0,gy1)
yy,xx=np.mgrid[0:H,0:W]; X=(xx+.5)/K; Y=(yy+.5)/K; rr=np.hypot(X-cx,Y-cy)
# local threshold: halfway between the brown and the light nearby, so hairlines keep their width
lo,hi=65.,222.
dark=up<(lo+hi)/2+8
dark&=(rr<ri-3)&(Y<gy1)
lab,n=nd.label(dark); sz=nd.sum(dark,lab,range(1,n+1)); print(n,sz)
keep=np.isin(lab,[i+1 for i in range(n) if sz[i]>400]); 
# the star eye: filled, drawn by hand below
ex,ey=1098/4,541/4
keep|=(np.hypot(X-ex,Y-ey)<9)
# ground line is drawn as geometry: mask only above it, feet run into it
keep&=(Y<gy1-1.6); z_=(Y>gy0-4); keep|=nd.binary_closing(keep,iterations=10)&z_&(Y<gy1-1.6)
kq=1100/(2*(ro+10)); ko_=(X>680/kq+cx-ro-10)&(X<707/kq+cx-ro-10)&(Y>816.2/kq+cy-ro-10)
strip=(Y>gy0-0.9); foot=nd.binary_dilation(np.zeros_like(keep)); 
for x in range(W):                                   # feet: a column stands on the line only if it is dark a little above it
    if not keep[int((gy0-2.2)*K),x]: keep[int((gy0-2.2)*K):,x]=False
np.save('keep.npy',keep)
from skimage.measure import find_contours
from scipy.interpolate import splprep,splev
dist=np.where(keep,1.,0.)
field=np.where(nd.binary_dilation(keep,iterations=6)|nd.binary_erosion(keep,iterations=0),(lo+hi)/2+8-up,-60.)     # >0 is ink
field[ko_]=-60
field[(np.hypot(X-ex,Y-ey)<9)]=60
def resample(p,step):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; n=max(8,int(d[-1]/step)); t=np.linspace(0,d[-1],n,endpoint=False); return np.c_[np.interp(t,d,p[:,0]),np.interp(t,d,p[:,1])]
def bez(tck,length,step=11.):
    n=max(1,int(round(length/step))); t=np.linspace(0,1,n+1); p=np.array(splev(t,tck)).T; d=np.array(splev(t,tck,der=1)).T/(3*n)
    return [(p[i]+d[i],p[i+1]-d[i+1],p[i+1]) for i in range(n)],p[0]
BZ=[]
def smooth(loop,sig=SIG):
    """One closed outline in source px -> dense points: corners found, each run between them one smoothing spline, the corner itself where the two runs meet."""
    st=0.25; p=resample(loop,st); n=len(p); w=int(3.2/st)
    g=nd.gaussian_filter1d(p,1.2/st,axis=0,mode='wrap')
    u=g-np.roll(g,w,0); v=np.roll(g,-w,0)-g
    ang=np.degrees(np.abs(np.arctan2(u[:,0]*v[:,1]-u[:,1]*v[:,0],(u*v).sum(1))))
    C=[]
    for i in np.argsort(-ang):
        if ang[i]<CORNER: break
        if all(min(abs(i-c),n-abs(i-c))>4.5/st for c in C): C.append(i)
    kk=1500/(2*(ro+10)); at=lambda x,y:(x/kk+cx-ro-10,y/kk+cy-ro-10)
    for D_ in [at(1131,1022)]: C=[c for c in C if np.hypot(*(p[c]-D_))>5]                # the trunk's curl is round
    for D_ in [at(589,930)]:                                                          # the far hind leg's other top corner is one
        j=int(np.argmin(np.hypot(*(p-D_).T)))
        if np.hypot(*(p[j]-D_))<1.3: C.append(j)
    C=sorted(C)
    if not C:
        q=np.r_[p,p[:1]]; tck,_=splprep(q.T,s=len(q)*sig**2,per=1); BZ.append([(bez(tck,n*st,8.),None)]); return np.array(splev(np.linspace(0,1,int(n*2)),tck)).T,[]
    runs=[]; cut=int(1.6/st)
    for a_,b_ in zip(C,C[1:]+[C[0]+n]):
        idx=np.arange(a_+cut,b_-cut+1)%n
        if len(idx)<8: idx=np.arange(a_+1,b_)%n
        q=p[idx]; tck,_=splprep(q.T,s=len(q)*sig**2,k=min(3,len(q)-1)); t=np.linspace(0,1,len(q)*2); runs.append((np.array(splev(t,tck)).T,bez(tck,len(q)*st)))
    out=[]; cs=[]
    for i,(r,_b) in enumerate(runs):
        nx=runs[(i+1)%len(runs)][0]; c=p[C[(i+1)%len(C)]]
        m=min(6,len(r)-1); m2=min(6,len(nx)-1)
        d1=r[-1]-r[-1-m]; d2=nx[0]-nx[m2]; d1=d1/np.hypot(*d1); d2=d2/np.hypot(*d2)
        det=d1[0]*-d2[1]+d2[0]*d1[1]; pt=c
        if abs(det)>0.12:
            e=nx[0]-r[-1]; t1=(e[0]*-d2[1]+d2[0]*e[1])/det; t2=(d1[0]*e[1]-d1[1]*e[0])/det
            if 0<t1<6 and 0<t2<6: pt=r[-1]+d1*t1
        gap=np.hypot(*(nx[0]-r[-1])); m_=d1+d2
        if pt is c and gap<4 and np.hypot(*m_)>0.8: pt=(r[-1]+nx[0])/2+m_/np.hypot(*m_)*gap*1.5          # a tip whose sides run together: drawn on to a point
        out+=list(r)+[pt]; cs.append(pt)
    BZ.append([(r[1],c_) for r,c_ in zip(runs,cs)]); return np.array(out),cs
LOOPS=[];CORN=[]
for c in find_contours(field,0):
    if len(c)<160: continue
    q=(c[:,::-1]+.5)/K
    o,cs=smooth(q); LOOPS.append(o); CORN+=cs
print(len(LOOPS),'outlines',len(CORN),'corners')
S=1000/ (2*(ro+10))                                  # the badge is a 1000-unit square
ox,oy=cx-(ro+10),cy-(ro+10)
g_=lambda v:'%.2f %.2f'%((v[0]-ox)*S,(v[1]-oy)*S)
d=''; nodes=0
def flow(e,c1prev,corner):
    t=np.subtract(e,c1prev); t=t/(np.hypot(*t)+1e-9); D_=np.hypot(*np.subtract(corner,e)); c1=e+t*D_*.5; return c1,(c1+np.asarray(corner))/2
for L_ in BZ:
    for i,((seg,p0),corner) in enumerate(L_):
        if i==0: d+='M'+g_(p0)
        else:
            k=L_[i-1][1]; c1,c2=flow(p0,seg[0][0],k); d+='C'+g_(c2)+' '+g_(c1)+' '+g_(p0)
        for c1,c2,e_ in seg: d+='C'+g_(c1)+' '+g_(c2)+' '+g_(e_); nodes+=1
        if corner is not None:
            c1,c2=flow(seg[-1][2],seg[-1][1],corner); d+='C'+g_(c1)+' '+g_(c2)+' '+g_(corner)
    if L_[-1][1] is not None:
        seg,p0=L_[0][0]; c1,c2=flow(p0,seg[0][0],L_[-1][1]); d+='C'+g_(c2)+' '+g_(c1)+' '+g_(p0)
    d+='Z'
print('curves',nodes)
E_=((ex-ox)*S,(ey-oy)*S)
pts=[]
for i in range(16):
    a=i*np.pi/8-np.pi/2; r=(6.8 if i%4==0 else 4.9 if i%2==0 else 2.3)*S
    pts.append('%.2f %.2f'%(E_[0]+r*np.cos(a),E_[1]+r*np.sin(a)))
star='M'+'L'.join(pts)+'Z'
c=500; rm=(ri+ro)/2*S; w=(ro-ri)*S; ly=((gy0+gy1)/2-oy)*S; lw=(gy1-gy0)*S; hx=np.sqrt(rm**2-(ly-c)**2)
art=lambda ink,eye:f'<circle cx="500" cy="500" r="{rm:.2f}" fill="none" stroke="{ink}" stroke-width="{w:.2f}"/><path d="M{c-hx:.2f} {ly:.2f}H{c+hx:.2f}" stroke="{ink}" stroke-width="{lw:.2f}"/><path fill="{ink}" fill-rule="evenodd" d="{d}"/>'+(f'<path fill="{eye}" d="{star}"/>' if eye else '')
svg=lambda body:f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1000">{body}</svg>'
INK='#4E3526'; PAPER='#FFFFFF'
open('out/mammoth_badge.svg','w').write(svg(f'<circle cx="500" cy="500" r="500" fill="{PAPER}"/>'+art(INK,PAPER)))
hole=lambda ink:art(ink,None).replace(d,d+star)     # transparent: the eye is cut through
open('out/mammoth_clear_brown.svg','w').write(svg(hole(INK)))
open('out/mammoth_clear_white.svg','w').write(svg(hole('#FFFFFF')))
print('badge in banner px: centre',400+cx,1230+cy-1103,'r',ro+10,len(d))
