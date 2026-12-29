from ui_portraits_edit import *
OLD='/home/user/descend-from-30/assets/Health_Bar/%s - 1 - Healthy.png'
WHO=[('joe','blond_man'),('vivianne','blond_woman'),('amina','dark_woman'),('alex','bald_man')]
G='/home/user/descend-from-30/assets/players/'
def old(c):
    m=Image.open(OLD%c).convert('RGBA');q=Image.new('RGBA',(351,351));q.paste(m,(35,0));a=q.resize((64,64),Image.LANCZOS);A=a.getchannel('A').point(lambda v:255 if v>110 else 0);a.putalpha(A);return a
def head(n):   # the game's own head and shoulders, blown up
    f=Image.open(G+n+'_v2/idle.png').convert('RGBA');k=f.height;f=f.crop((0,0,k,k));b=f.getbbox();cx=(b[0]+b[2])//2;f=f.crop((cx-16,b[1]-2,cx+16,b[1]+30));return f.resize((64,64),0)
CL=" The first is a blond man of about thirty with short side-swept hair, olive jacket, rust brown shirt. The second is a blonde woman of about forty with long hair, bottle green coat, oatmeal roll-neck jumper. The third is a South Asian nurse of about thirty with black hair tied in a low bun, blue work top with a small white name badge. The fourth is a bald Black man of about fifty, brown work jacket over a teal and orange striped jumper."
NO=" Not anime, not manga, not cute, not a doll: ordinary tired British adults with real noses, small narrow eyes, heavy lids, defined cheekbones and jaws. Head turned three quarters to the right, looking right, never facing the viewer. Bust with shoulders, no background."
if __name__=='__main__':
    o=[old(c) for _,c in WHO];h=[head(n) for n,_ in WHO]
    for i in range(4): o[i].save(f'out/o{i}.png');h[i].save(f'out/h{i}.png')
    edit('T1',o,"Redraw as clean chunky pixel art with few flat colours and firm dark outlines, same pose and same head angle, keeping their faces grown-up and realistic, and give them these clothes."+CL+NO,4)
    edit('T2',o,"Redraw in a moody film noir pixel art style like a grim 1990s adventure game: strong side light from the right, half of each face in deep shadow, few muted colours, broken dark outline, rough brush-like clusters of pixels, same head angle, and give them these clothes."+CL+NO,4)
    edit('T3',h,"Turn each into a larger bust portrait in exactly the same blocky style as the small figure: big square pixels, flat planes of colour, no fine detail, eyes only as two solid black rectangles, the nose a single lighter block, simple hair shapes, no smooth curves, body and head turned three quarters to the right."+CL,4)
