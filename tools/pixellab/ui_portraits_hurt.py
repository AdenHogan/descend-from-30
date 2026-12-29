from ui_portraits_edit import *
def four(): return [load('J3_0'),load('P_vivianne64_0'),load('P_amina64_0'),load('P_alex64_0')]
KEEP=" Keep each person's identity, hair style, clothes, framing, outline and pixel size exactly the same as the original."
if __name__=='__main__':
    F=four()
    edit('S3',F,"The same people after a rough fight: a purple bruise under one eye, a small cut on the cheek with a little blood, a sticky plaster on the forehead, hair messier, worried pained expression with the eyebrows raised in the middle and teeth slightly showing."+KEEP,2)
    edit('S6',F,"The same people barely standing: a blood-stained white bandage wrapped round the forehead, one eye swollen nearly shut, blood running from the hairline and the corner of the mouth, pale sweaty skin with dark rings under the eyes, torn collar, exhausted half-closed eyes, mouth open and gasping."+KEEP,2)
