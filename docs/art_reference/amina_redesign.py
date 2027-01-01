# design sheet for the new Amina at true size, x12
from PIL import Image
P={'.':None,'a':'332e40','b':'575069','c':'1f1b28','d':'aa6a3e','f':'86502e','i':'623522','e':'000000','w':'f2f5f6',
'T':'e0623c','U':'b8452c',          # hair ribbons
'o':'e8843a','O':'bc5f28','Q':'f4a660', # tee
'k':'3a5a5c','K':'2a4346','j':'4e7476','J':'1c2e32', # jacket, x = zip/trim
'x':'c8b48a',
'p':'5678b2','q':'385286','r':'263660','s':'7f9fd0', 'm':'2b2c3a','n':'1d1e29','l':'40425a', 'g':'e2ded6','h':'a09b94','v':'faf7f0'}
HEAD='''
...cbba......abc..
..cbbaac....abbac.
..caaaacaaaacaaac.
..caaaaabbcbbaaac.
...ccaabbacaabacc.
....TabbaacaabaT..
....UaaacddddacU..
.....aacddddddac..
.....aafeeddeecc..
.....aafeeddeecc..
.....affdddddfff..
......wdddddddf...
.......ddddddff...
........dddff.....'''.strip('\n').split('\n')
# second look (owner: the skirt "would look better without the jeans and just have her legs or tights", and it looked small under so much jacket): a jacket cropped at the waist, narrower, over a skirt that flares
BODY='''
.........iiii.....
......jj.ffff.jj..
.....jkkoffffokK..
....jkkkkoQQokkKK.
...jkkKkkkooOkkKK.
...jkkKkkkooOkkKKJ
...jkkKkkkooOkkKKJ
...kkkKkkkooOkkKKJ
...kkkKkkkooOkkKKJ
...kkKKkkkooOkkKKJ
...kkKKkxkooOkkKKJ
...kKKKkkkooOkkKKJ
...KKKKKKKooOKKKKJ
...fddJJJJooOJJJff
...fdd.mmmmmmmnnff
....ff.lmmmmmmnnf.
......lmmmmmmmmnn.
......lmmmnmmmnmnn
.....lmmmmnmmmnmnn
.....lmmmnmmmmnmnn
.....nnnnnnnnnnnnn'''.strip('\n').split('\n')
LEGS='''
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......vgg...vvggg.
......hhh...hhhhh.'''.strip('\n').split('\n')
BOOTS='''
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......yyz...yyz...
......tuu...tuu...
......tuu...tuu...
......tuu...tuu...
......tuu...tuu...
......tuu...ttuuu.
......XXX...XXXXX.'''.strip('\n').split('\n')
JEANS='''
.....ppppqqqqqq...
.....pppqrrqqqq...
.....ppqr.rpqqr...
.....ppq...ppqr...
.....spq...spq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppq....
.....ppq...ppqr...
.....vgg...vvggg..
.....hhh...hhhhh..'''.strip('\n').split('\n')
def im(rows,pal=P):
    w=max(map(len,rows)); m=Image.new('RGBA',(w,len(rows)))
    for y,r in enumerate(rows):
        for x,c in enumerate(r):
            if pal.get(c): h=pal[c]; m.putpixel((x,y),(int(h[:2],16),int(h[2:4],16),int(h[4:],16),255))
    return m

P.update({'y':'3a3448','z':'262232','t':'5a3a2c','u':'3c261e','X':'1c1412'})       # plum-black tights, brown boots
# the red jacket (owner: "I like the red jacket though. That's great and the orange t shirt. So keep those and refine"), a cream zip and collar edge
P.update({'k':'9a3442','K':'702634','j':'bc5260','J':'4a1824','x':'e6d8b8'})
bare=dict(P); bare.update({'y':'aa6a3e','z':'86502e'})
def fig(legs,pal=P): return im(HEAD+BODY+legs,pal)
den=dict(P); den.update({'m':'5678a8','n':'3c5888','l':'7c9ccc'})
pla=dict(P); pla.update({'m':'c8a24c','n':'96742e','l':'e2c478'})
J=HEAD+BODY[:13]+['...fddJJJJooOJJJff','...fddppppqqqqqqff','....ffpppqqqqqqf..']+JEANS[2:]
# third look (owner: the skirt is "triangular... makes her look like a man wearing a skirt"): it was the toilet-door sign on Joe's own square body. Her own build: small shoulders, a waist, hips, legs together
TOP='''
.........iii......
.......j.fff.j....
......jkoffookK...
.....jkkkoQOkkKK..
....jkkKkkoOkkKK..
....jkkKkkoOkkKKJ.
....kkkKkkoOkkKKJ.
....kkKKkkoOkkKKJ.
....kkKJkkoOkKJKJ.
....kkKJkkoOkKJKJ.
....kKKJxkoOkKJKJ.
....KKKJKKoOKKJJJ.
....fdJ.JJoOJJ.ff.
....fd..oooOO..ff.
.....f..oooOO..f..'''.strip('\n').split('\n')
STRAIGHT='''
.......lmmmmmn....
.......lmmmmmnn...
......lmmmnmmmn...
......lmmmnmmmn...
......lmmmnmmmn...
......nnnnnnnnn...'''.strip('\n').split('\n')
SHORTS='''
.......lmmmmmn....
.......lmmmmmnn...
......lmmmnmmmn...
......lmmmnnmmn...
......nnnn.nnnn...
.......yyz.yyz....'''.strip('\n').split('\n')
SLIM=['.......yyz.yyz....']*9+['.......vgg.vvgg...','.......hhh.hhhhh..']
TALLB=['.......yyz.yyz....']*4+['.......ttu.ttu....']*5+['.......ttu.ttuuu..','.......XXX.XXXXX..']
DEN='''
.......sppppq.....
.......spppqqqq...
.......sppqpppq...
.......sppqpppq...
.......ppr.pppq...
.......ppq.ppq....'''.strip('\n').split('\n')+['.......ppq.ppq....']*8+['.......ssp.ssp....','.......vgg.vvgg...','.......hhh.hhhhh..']
def whole(*parts,pal=P):
    m=im(HEAD+TOP+sum(parts,[]),pal); assert m.height==46,m.height; return m
# fourth look (owner: "skirt is too tight now like booty shorts. Hate it"): loose, pleated, to just above the knee; or jeans with room in them
PLEAT='''
.......mmmmmmn....
......lmmnmmnmn...
......lmmnmmnmn...
......lmmnmmnmmn..
......lmmnmmnmmn..
......lmmnmmnmmn..
......lmmnmmnmmn..
.....lmmnmmmnmmn..
.....lmmnmmmnmmn..
......nn.nnn.nn...'''.strip('\n').split('\n')
LOOSE='''
.......spppqqq....
......sppppqqqq...
......spppqpqqq...
......spppqpppq...
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......spppr.pppq..
......sssp..sssp..
.......vgg..vvgg..
.......hhh..hhhhh.'''.strip('\n').split('\n')
def legs(n,rows): return rows[-n:]
# fifth look (owner: "don't make her so slim"): a fuller build, still her own, and the bigger jacket they asked for
FULL='''
.........iiii.....
.......j.ffff.j...
......jkoffffokK..
.....jkkkoQQokkKK.
....jkkKkkooOkkKK.
...jkkkKkkooOkkKKJ
...jkkkKkkooOkkKKJ
...kkkKkkkooOkkKKJ
...kkkKJkkooOkkJKJ
...kkKKJkkooOkkJKJ
...kkKKJkxooOkkJKJ
...kKKKJkkooOkkJKJ
...KKKJJKKooOKKJJJ
...fddJJJJooOJJJff
...fdd.oooooOO..ff'''.strip('\n').split('\n')
J1='''
......sppppqqqq...
......spppqqqqqq..
......spppqqpppq..
......spppr.pppq..
......spppr.sppq..'''.strip('\n').split('\n')
JL=['......spppr.pppq..']
SHOE=['.......vvgg.vvgg..','.......hhhh.hhhhh.']
BOOT=['......tttuu.ttuu..']*3+['......tttuu.ttuuu.','......XXXXX.XXXXX.']
SK='''
......lmmmmmmnn...
......lmmmmmmmnn..
......lmmmnmmmnn..
.....lmmmmnmmmmnn.
.....lmmmnmmmmmnn.
.....lmmmnmmmmmnn.
.....nnnnnnnnnnnn.'''.strip('\n').split('\n')
TI=['......yyyz..yyyz..']
def full(*parts,pal=P):
    m=im(HEAD+FULL+sum(parts,[]),pal); assert m.height==46,m.height; return m
dk=dict(P); dk.update({'p':'3e4e78','q':'2b3758','r':'1e2640','s':'566a9a'})
opts=[('Joe',None),('1: blue jeans',full(J1,JL*9,['......ssssp.sssp..'],SHOE)),('2: jeans, boots',full(J1,JL*7,BOOT)),('3: dark jeans',full(J1,JL*10,SHOE,pal=dk)),('4: denim skirt',full(SK,TI*8,SHOE,pal=den))]
# sixth look (owner: "previous designs were fine just the skirt was looking too triangular"): the SECOND look's body, jacket and legs exactly as they were, and a skirt that hangs straight
def worn(legs,pal=P):
    sk=['...fddmmmmmmmmnnff','....fflmmmmmmmnnf.','.....lmmmmmmmmnn..']+['.....lmnmmmmnmnn..']*3+['.....nnnnnnnnnnn..']      # a pixel past the leg on both sides (owner)
    return im(HEAD+BODY[:14]+sk+legs,pal)
bden=dict(den); bden.update({'y':'aa6a3e','z':'86502e'})
opts=[('Joe',None),('A: black, tights',worn(LEGS)),('B: black, boots',worn(BOOTS,bare)),('C: denim, tights',worn(LEGS,den)),('D: denim, boots',worn(BOOTS,bden))]
joe=Image.open('assets/players/joe_v2/idle_native.png').convert('RGBA').crop((0,0,18,46)); opts[0]=('Joe',joe)
from PIL import ImageDraw,ImageFont
F=ImageFont.truetype(__import__('glob').glob('assets/fonts/**/Jersey10*.ttf',recursive=True)[0],32)
W=Image.new('RGBA',(1420,690),(90,92,96,255)); d=ImageDraw.Draw(W)
for i,(t,m) in enumerate(opts): print(t,m.size); W.alpha_composite(m.resize((m.width*13,m.height*13),0),(20+i*282,625-m.height*13)); d.text((30+i*282,645),t,font=F,fill=(240,236,226,255))
W.save('docs/art_reference/amina_redesign.png')
