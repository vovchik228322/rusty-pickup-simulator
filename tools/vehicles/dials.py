"""Bake the original printed gauge faces and chassis lettering before GLB export."""
from pathlib import Path
from math import sin, cos, radians
from PIL import Image, ImageDraw, ImageFont

out = Path(__file__).parent / 'print'
out.mkdir(exist_ok=True)
font = '/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf'
def face(name, maximum, unit, step):
    im = Image.new('RGB',(512,512),'#222923')
    d = ImageDraw.Draw(im)
    d.ellipse((9,9,503,503),outline='#a08b65',width=4)
    for i in range(49):
        a = radians(-216 + i*252/48)
        big = i % (48//(maximum//step)) == 0
        def pos(r): return 256+cos(a)*r,256+sin(a)*r
        color = '#e39664' if i >= 41 else '#e6d4a9'
        d.line((pos(198 if big else 211),pos(230)), fill=color,width=7 if big else 3)
        if big:
            d.text(pos(167),str(round(i*maximum/48)),font=ImageFont.truetype(font,36),anchor='mm', fill=color)
    d.text((256,316),unit,font=ImageFont.truetype(font,28),anchor='mm',fill='#dbceae')
    d.text((256,371),'RIVER WORKS',font=ImageFont.truetype(font,18),anchor='mm',fill='#b5af96')
    im.save(out/(name+'.png'))
face('speed',180,'km/h',30)
face('tach',6,'x1000 rpm',1)
face('bike',60,'km/h',10)
for name, text, bg, fg in [('grille','R I V E R','#342f29','#d5c8a9'),('plate','СК  •  0847','#e3c9a0','#3f4540'),('badge','FIELDLINE  /  80','#40443b','#eee3c5'),('bikebadge','VOLNA  50','#154c4c','#f4e3b2')]:
    im = Image.new('RGB',(600,104),bg)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((4,4,595,99),radius=10,outline=fg,width=3)
    d.text((300,51),text,anchor='mm',font=ImageFont.truetype(font,51),fill=fg)
    im.save(out/(name+'.png'))
