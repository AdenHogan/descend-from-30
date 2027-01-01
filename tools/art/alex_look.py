"""ALEX AS SETTLED (owner, 2027-01-01: "Blue t shirt is best"): the blue T-shirt in place of the jacket that made him "a black version of joe", from the five sides the service animates. His legs, boots and keys are
the old drawing's; the shirt, the arms and, turned away, the head are drawn here. NOT in the game until he is animated again. `python3 tools/art/alex_look.py out.png` = a sheet beside Joe.
Turned away (north-east) it is the BACK of his head: the near ear round towards the right, a sliver of the far one on the left, the eye at the very edge ("the head looks like side profile on a NE facing body")."""
import os
import sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'pixellab')]
from PIL import Image  # noqa: E402
import cast_grips as H  # noqa: E402

PAL = {'a': '8c5a44', 'b': 'a87a5c', 'c': '6c4232', 'd': '4c2c22', 'e': '000000', 't': '4e5366', 'w': '3b3f4f', 'y': '292c38',      # skin, eye, jeans
       'H': '8cc4d0', 'L': '62a4b8', 'T': '438299', 'D': '306379', 'K': '22475a',
       'W': 'efe6d0', 'X': 'c2b79c', 'Y': '8f866f', 'O': 'dd7a3c', 'P': 'ad5728', 'Q': '78391d'}                                      # the stripe round the chest: cream over orange                                                  # the shirt: lit from the upper left, as they all are
VIEWS = {                                                                    # view -> (the first row drawn here, the rows); every row below is the old drawing's
'south-east': (23, '''
......KKcccKK......
.....LLTKKKTTT.....
...HHLLLTTTTTTDD...
..HLLDLLLTTTTDDDK..
..HLTDLLTTTTTDDDK..
..LLTDLLTTTTTDDDK..
..LTTDLTTTTTTDDDK..
..LTTDLTTTTTTDDDK..
..KKKKLTTTTTTDDKK..
..aacDLTTTTTTDDcc..
..aacDLTTTTTTDDcc..
..aacDLTTTTTTDDcc..
..aacDLTTTTTTDDdd..
..cccDLTTTTTTDDcca.
.caaaDLTTTTTTDDcca.
.caaaaLTTTTTTDDcc..
.caaaDLTTTTTTDD....
..cccDTTTTTTTDD....
.....KKKKKKKKKK....
.....tttwwwwww.....
.....tttwwwwww.....'''),
'south': (23, '''
......TKccccKT.....
.....LLTKKKKTTT....
...HHLLLTTTTTTTDD..
..HLLDLLLTTTTDDTDK.
..HLTDLLTTTTTDDTDK.
..LLTDLLTTTTTDDTDK.
..LTTDLTTTTTTDDTDK.
..LTTDLTTTTTTDDTDK.
..KKKKLTTTTTTDDKKK.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..cccDLTTTTTTDDccc.
.caaaDLTTTTTTDDaaac
.caaaaLTTTTTTDaaaac
.caaaDLTTTTTTDDaaac
..cccDTTTTTTTDDccc.
.....KKKKKKKKKK....
.....tttwwwwttt....
.....tttwwwwttt....'''),
'east': (10, '''
....aaaaa....
..aabbaaaa...
.aabbaaaaaa..
.abbaaaaaaa..
.abaaaaaddaa.
.caaaaaaaaaa.
.ccabcaaeeaa.
.dcabcaaeeaa.
.dcacdaaaaaa.
..dcaaaaaaa..
...dccaaaac..
....dccccc...
....cccc.....
...KKKKKKK...
..DLLLLTTT...
.DLHHLLTTTD..
.DDHLLTDTTD..
.DDHLTTDTTD..
.DDLLTTDTTD..
.DDLTTTDTTD..
.DDLTTTDTTD..
.DDKKKKKTTD..
.DDaaacDTTD..
.DDaaacDTTD..
.DDaaacDTTD..
.DDaaacDTTD..
.DDccccDTTD..
.DDaaaacTTD..
.DcaaaaaTTD..
.DcaaaacDTD..
.DDcccDTTTD..
.KKKKKKKKKK..
..ywttttw....
..ywttttw....'''),
'north-east': (9, '''
...................
......aaaaa........
....aabbaaaaa......
....abbaaaaaaa.....
...aabaaaaaaaa.....
...aaaaaaaaaadd....
...aaaaaaaaaaaa....
..caaaaaabcaaee....
..daaaaaabcaaee....
...caaaaacdaaaa....
...ccaaaaaaaaac....
....cccaaaaaac.....
.....cccccccc......
......ccccc........
.....KKKKKKKK......
....LLLLLTTTDL.....
...DLLLLTTTTDHL....
..KDLLLTTTTTDHLT...
.KKDLLTTTTTTDLLT...
.KKDLTTTTTTDDLTT...
.KKDLTTTTTTDDLTT...
.KKDTTTTTTTDDLTTD..
.KKDTTTTTTTDDKKKK..
.ccDTTTTTTTDDaaa...
.ccDTTTTTTTDDcaa...
.ccDTTTTTTTDDcaaa..
.ccDTTTTTTTTDDcaa..
.ddDTTTTTTTTDDcccaa
cccDTTTTTTTTDD.caaa
cccDTTTTTTTTDD.caa.
.ccDTTTTTTTTDD..c..
...DTTTTTTTTDD.....
...KKKKKKKKKKK.....
...jjjjjjjttt......'''.replace('j', 'w')),
'north': (19, '''
.....caaaaaaaac....
.....ccaaaaaacc....
......cccccccc.....
........cccc.......
......LKKKKKKT.....
.....LLLDDDDTTT....
...HHLLLLTTTTTTDD..
..HLLDLLLTTTTDDTDK.
..HLTDLLLTTTTDDTDK.
..LLTDLLTTTTTDDTDK.
..LTTDLLTTTTTDDTDK.
..LTTDLTTTTTTDDTDK.
..KKKKLTTTTTTDDKKK.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..aacDLTTTTTTDDacc.
..cccDLTTTTTTDDccc.
.caaaDLTTTTTTDDaacc
.caaaDLTTTTTTDDaacc
.caacDLTTTTTTDDcacc
..cc.DTTTTTTTDD.cc.
.....KKKKKKKKKK....
.....tttwwwwttt....'''),
}

STRIPE = {'south-east': 28, 'south': 28, 'east': 28, 'north-east': 28, 'north': 28}                                                 # its upper row ...
BODY = {'south-east': range(5, 15), 'south': range(5, 15), 'east': (1, 2, 7, 8, 9, 10, 11), 'north-east': range(3, 13), 'north': range(5, 15)}         # ... and the columns it is on: the body, never the sleeves ("it just looks like one unbroken line")
BANDS = ({'H': 'W', 'L': 'W', 'T': 'W', 'D': 'X', 'K': 'Y'}, {'H': 'O', 'L': 'O', 'T': 'O', 'D': 'P', 'K': 'Q'})

KEYS = ('d0a644', 'f6dc84', 'e4eaee', '9aa8b2')


def ink(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def picture(d):
    """His whole figure from one side, on the service's 64 px canvas."""
    f = H.still('alex_before', d).copy(); px = f.load(); x0 = f.getbbox()[0]; y0, rows = VIEWS[d]; rows = rows.strip('\n').split('\n')
    for y, r in enumerate(rows):
        assert len(r) == len(rows[0]), (d, y, r)
        for x in range(f.width): px[x, y0 + y] = (0, 0, 0, 0)
        if 0 <= y0 + y - STRIPE[d] < 2: r = ''.join(BANDS[y0 + y - STRIPE[d]].get(k, k) if x in BODY[d] else k for x, k in enumerate(r))
        for x, k in enumerate(r):
            if k != '.': px[x0 + x, y0 + y] = ink(PAL[k])
    if d in ('north', 'north-east'):                                         # the keys at the front of his right hip: hidden by him from behind, their edge alone when he is turned away
        for y in range(42, 48):
            for x in range(x0, x0 + 19):
                if px[x, y][3] and '%02x%02x%02x' % px[x, y][:3] in KEYS: px[x, y] = ink(PAL['t'])
        if d == 'north-east':
            for y, k in ((43, 'd0a644'), (44, 'e4eaee'), (45, '9aa8b2')): px[max(x for x in range(x0, x0 + 16) if px[x, y][3]), y] = ink(k)
    return f


def main(out):
    W = Image.new('RGBA', (6 * 245, 620), (90, 92, 96, 255))
    for i, f in enumerate([H.still('joe', 'south-east')] + [picture(d) for d in VIEWS]):
        b = f.getbbox(); m = f.crop((b[0], b[3] - 48, b[2], b[3])); W.alpha_composite(m.resize((m.width * 12, m.height * 12), 0), (i * 245 + 10, 22))
    W.save(out)


if __name__ == '__main__': main(sys.argv[1])
