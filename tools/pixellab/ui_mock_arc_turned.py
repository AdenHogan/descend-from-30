from arc import *
def av(v,m):
    p=np.array(m)[...,3]>0;top=int(np.nonzero(p.any(1))[0][0]);rows=p[top+4:top+30];xs=np.nonzero(rows.any(0))[0];cx=(xs[0]+xs[-1])/2
    cy=top+21;R=34;g=ringed(v,R=R+2);p2=up(m,2);H=g.height//2
    ox=int(max(0,H-cx*2));oy=int(max(0,H-cy*2));W=int(max(ox+cx*2+H,ox+128));o=Image.new('RGBA',(W,oy+128))
    gx,gy=int(ox+cx*2-H),int(oy+cy*2-H);o.alpha_composite(g.crop((0,0,g.width,min(g.height,o.height-gy))),(gx,gy));o.alpha_composite(p2,(ox,oy));return o
def L(k): return [r7.load(f'{k}_{i}') for i in range(4)]
if __name__=='__main__':
    import arc
    arc.avatar=av
    T=[('T1','1. Grounded'),('T2','2. Noir'),('T3','3. Same blocks as the game')]
    o=Image.new('RGBA',(1152,690),(30,27,34,255))
    for r,(k,t) in enumerate(T):
        otext(o,(20,120+r*226),t.split('. ')[0]+'.',16,(246,200,60,255),True,'lm')
        for j,w in enumerate({'T1':['Grounded'],'T2':['Noir'],'T3':['Same blocks','as the game']}[k]): otext(o,(44,120+r*226+j*20),w,16,(255,246,222,255),False,'lm')
        for c,m in enumerate(L(k)):
            a=av((1,.7,.45,.2)[c],m);put(o,a,240+c*230,226*r+214-a.height)
    for c,n in enumerate(('Joe','Vivianne','Amina','Alex')): otext(o,(240+c*230+80,14),n,16,(246,200,60,255),True,'mm')
    o.convert('RGB').save('arc8a.png')
    o=Image.new('RGB',(1152,3*300))
    for r,(k,t) in enumerate(T):
        s=scene3(.72,L(k)[0]);otext(s,(330,372),t,16,(255,246,222,255),True,'lm') if 0 else None
        o.paste(s.convert('RGB').crop((0,348,1152,648)),(0,r*300))
    o.save('arc8b.png')
