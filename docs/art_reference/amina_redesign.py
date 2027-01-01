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
BODY='''
.........iiii.....
......jj.ffff.jj..
.....jkkoffffokKK.
...jkkkkkoQQokkKK.
..jkkkKkkkooOkkKKK
..jkkKkkkkooOkkKKK
..jkkKkkkkooOkkKKK
..kkkKkkkkooOkkKKJ
..kkkKkkkkooOkkKKJ
..kkkKkkkkooOkkKKJ
..kkKKkkkkooOkkKKJ
..kkKKxkkkooOkkKKJ
..kKKKkkkkooOkkKKJ
..KKKKkkkkooOkkKJJ
..fddJkkkkooOkkKff
..fddJKKKKooOKKKff
...ffJJJJJooOJJJf.'''.strip('\n').split('\n')
JEANS='''
.....pppqqqqqqq...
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
.....ppq...ppqr...
.....vgg...vvggg..
.....hhh...hhhhh..'''.strip('\n').split('\n')
SKIRT='''
.....lmmmmmmmnn...
.....lmmmmmmmmnn..
....lmmnmmmnmmnn..
....lmmnmmmnmmnnn.
....nnnnnnnnnnnnn.
.....ppq...ppqr...
.....spq...spq....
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
import sys
A=im(HEAD+BODY+JEANS); B=im(HEAD+BODY+SKIRT)
P2=dict(P); P2.update({'k':'8a3240','K':'652330','j':'ae4a56','J':'451720'})
C=im(HEAD+BODY+SKIRT,P2)
P3=dict(P); P3.update({'k':'3c3e4c','K':'2a2b37','j':'565a6c','J':'1b1c25','m':'7a9ac8','n':'5474a6','l':'9ab6dc'}); D=im(HEAD+BODY+SKIRT,P3)
joe=Image.open('assets/players/joe_v2/idle_native.png').convert('RGBA').crop((0,0,18,46))
W=Image.new('RGBA',(1420,640),(90,92,96,255))
for i,m in enumerate((joe,A,B,C,D)): W.alpha_composite(m.resize((m.width*13,m.height*13),0),(20+i*282,625-m.height*13))
W.save('docs/art_reference/amina_redesign_raw.png'); print(A.size)

from PIL import ImageDraw,ImageFont
d=ImageDraw.Draw(W); F=ImageFont.truetype([__import__('glob').glob('assets/fonts/**/Jersey10*.ttf',recursive=True)][0][0],32)
N=Image.new('RGBA',(1420,690),(90,92,96,255)); N.paste(W,(0,0)); d=ImageDraw.Draw(N)
for i,t in enumerate(('Joe','1: no skirt','2: black skirt','3: red jacket','4: denim skirt')): d.text((30+i*282,645),t,font=F,fill=(240,236,226,255))
N.save('docs/art_reference/amina_redesign.png')
