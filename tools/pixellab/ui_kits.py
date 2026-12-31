from ui_gen import *
from PIL import Image,ImageDraw
W,H=512,384
def concept(lift):
    m=Image.new('RGB',(W,H),(255,255,255));d=ImageDraw.Draw(m)
    f,i,e=(120,120,130),(40,36,44),(20,20,24)
    def box(x,y,w,h,t=8): d.rectangle([x,y,x+w,y+h],fill=f,outline=e,width=2); d.rectangle([x+t,y+t,x+w-t,y+h-t],fill=i)
    box(12,12,92,110,10)                        # portrait
    if lift:
        d.rectangle([124,20,500,72],fill=f,outline=e,width=2)
        for n in range(11): d.ellipse([134+n*33,31,134+n*33+28,59],fill=(60,170,90) if n>1 else (200,70,50),outline=e,width=2)
    else:
        box(124,20,376,52,13)
        d.ellipse([116,12,184,80],fill=f,outline=e,width=2)
    box(124,92,64,64,8)                         # slot
    for x in (212,290): d.ellipse([x,92,x+60,152],fill=f,outline=e,width=2)
    box(372,92,128,44,8)                        # counter
    d.rectangle([12,184,240,232],fill=f,outline=e,width=2); d.rectangle([20,190,56,226],fill=(220,220,220),outline=e,width=2)
    box(12,252,300,120,8)
    box(332,168,168,204,10)
    return m
L="A matching set of separate empty game interface parts, spaced apart, front view: a portrait frame with a dark empty window, %s, a square item slot, two round buttons (one with an open hand symbol, one with a clenched fist symbol), a small counter plate, a long label with a blank key cap at its left end, a wide message panel, a tall item card panel. No text, no letters, no numbers. Hand-made pixel art, limited palette, chunky readable shapes, uneven and characterful, not symmetrical ornament. "
bar="a long thick gauge with an empty dark channel and a round badge with a running shoe symbol at its left end"
J={
'A2':(L%bar+"Made from the door fittings and signs of an old British block of flats: bottle green and royal blue enamel sign plates chipped to rust at the edges, stamped brass number plates, slotted screws, a brass letterbox flap.","bottle green and royal blue enamel, aged brass, cream, rust",0),
'B2':(L%bar+"Made from paper scraps and sticky tape found in a flat: torn teal damask wallpaper, a photo print with white border, kraft luggage labels with string, torn cardboard, masking tape, sticking plasters, red drawing pins. Irregular torn edges, each piece slightly askew.","cream paper, teal wallpaper, brick red, mustard yellow, kraft brown",0),
'C2':(L%"a long steel plate holding a row of eleven round lift push buttons, the first two glowing red and the other nine glowing bright green"+"Made from the control panel of a tired 1970s British lift: brushed steel plates with scratches and fingerprints, fat round push buttons with coloured light behind them, a strip of orange indicator light, black rubber edges, hex bolts, a peeling sticker.","brushed steel, black rubber, glowing green, amber and red lamps, cream buttons",1),
}
if __name__=='__main__':
    for k,(d,p,l) in J.items():
        concept(l).save(f'out/{k}_c.png'); print(k,ui(k,d,W,H,p,21,f'out/{k}_c.png'))
