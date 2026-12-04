"""Bake the original tileable 2K ground and wood maps. Requires NumPy, Pillow and SciPy."""
from pathlib import Path
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates

DEST = Path(__file__).resolve().parents[2] / "assets/materials"
SIZE = 2048
rng = np.random.default_rng(90731)
pen = random.Random(49072)
y, x = np.indices((SIZE, SIZE), dtype=np.float32)
responses = []


def noise(cells_x, cells_y=None):
    """Sample a periodic coarse lattice, independent of the output resolution."""
    cells_y = cells_y or cells_x
    values = rng.normal(size=(cells_y, cells_x)).astype('float32')
    return map_coordinates(values, (y*cells_y/SIZE, x*cells_x/SIZE),
                           order=3, mode='grid-wrap')


def bytes_image(rgb):
    return Image.fromarray(np.uint8(np.clip(rgb, 0, 255)))


def store(name, rgb, height, strength, roughness):
    bytes_image(rgb).save(DEST / (name+'.jpg'), quality=94, subsampling=0)
    relief = gaussian_filter(height.astype('float32'), .68, mode='wrap')
    dx = (np.roll(relief, 1, 1)-np.roll(relief, -1, 1))*strength
    dy = (np.roll(relief, -1, 0)-np.roll(relief, 1, 0))*strength
    length = np.sqrt(1+dx*dx+dy*dy)
    encoded = np.stack((dx/length, dy/length, 1/length), axis=-1)
    bytes_image(127.5+127.5*encoded).save(DEST / (name+'_n.png'))
    if roughness is not None:
        responses.append(bytes_image(roughness).resize((1024, 1024), Image.Resampling.BOX))
    print(name, flush=True)


def polygon(pens, points, values):
    xs, ys = zip(*points)
    sx = [0] + ([SIZE] if min(xs)<0 else [-SIZE] if max(xs)>=SIZE else [])
    sy = [0] + ([SIZE] if min(ys)<0 else [-SIZE] if max(ys)>=SIZE else [])
    for ox in sx:
        for oy in sy:
            path = [(int(px+ox), int(py+oy)) for px, py in points]
            for brush, value in zip(pens, values):
                brush.polygon(path, fill=value)


def mineral(soil=False):
    # Each chip has an irregular outline, a shallow facet and a different mineral tone.
    background = 113 if soil else 110
    binder = background + (12 if soil else 7)*noise(14) + 10*noise(155)
    color = bytes_image(np.stack((binder+12, binder+3, binder-11) if soil
                                  else (binder*1.01, binder, binder*.99), axis=-1))
    height = Image.new('L',color.size,77)
    pens = ImageDraw.Draw(color), ImageDraw.Draw(height)
    for i in range(98000 if soil else 124000):
        px, py = pen.randrange(SIZE), pen.randrange(SIZE)
        radius = min(17, 1.0+pen.expovariate(.26 if soil else .34))
        count = pen.randint(4,7)
        phase = pen.random()*math.tau
        points=[]
        for k in range(count):
            angle=phase+k*math.tau/count
            r=radius*pen.uniform(.65,1.18)
            points.append((px+r*math.cos(angle),py+.72*r*math.sin(angle)))
        v=int(min(209,max(48,pen.gauss(127 if soil else 149,29))))
        tone=(v+14,v+4,v-11) if soil else (v+pen.randint(-5,5),v,v-pen.randint(-4,7))
        lift=pen.randint(100,185)
        polygon(pens, points, (tone,lift))
        if radius>3:
            polygon(pens, [points[0],points[1],(px,py),points[-1]],
                    (tuple(min(244,t+13) for t in tone),min(227,lift+16)))
    fine=rng.normal(0,4,(SIZE,SIZE)).astype('float32')
    h=np.asarray(height).astype('float32')+fine
    rgb=np.asarray(color).astype('float32')+fine[:,:,None]
    return rgb,h


def asphalt():
    rgb,h=mineral()
    store('asphalt',rgb,h,.011,219-0.18*(h-90)+noise(53)*7)


def grass():
    bed=100+14*noise(19)+7*noise(140)
    color=bytes_image(np.stack((bed*.93,bed*1.04,bed*.63),axis=-1))
    height=Image.new('L',color.size,38)
    pens=ImageDraw.Draw(color),ImageDraw.Draw(height)
    for i in range(41000):
        cx,cy=pen.randrange(SIZE),pen.randrange(SIZE)
        heading=pen.random()*math.tau
        straw=pen.random()<.22
        for leaf in range(pen.randint(3,6)):
            a=heading+pen.uniform(-1.3,1.3)
            length=pen.uniform(8,36)
            width=pen.uniform(1.3,3.8)
            dx,dy=math.cos(a),math.sin(a)
            lean=pen.uniform(-4,4)
            end=(cx+dx*length-dy*lean,cy+dy*length+dx*lean)
            mid=(cx+dx*length*.45,cy+dy*length*.45)
            left=(mid[0]-dy*width,mid[1]+dx*width)
            right=(mid[0]+dy*width,mid[1]-dx*width)
            v=pen.randint(-26,22)
            tone=(155+v,149+v,92+v) if straw else (104+v,128+v,70+v)
            lifted=pen.randint(100,175)
            polygon(pens,[(cx,cy),left,end,right],(tone,lifted))
            if length>19:
                polygon(pens,[(cx,cy),mid,end,left],(tuple(t+10 for t in tone),lifted+11))
    rgb=np.asarray(color).astype('float32')
    variation=(noise(11)*5+noise(93)*2)[:,:,None]
    h=np.asarray(height).astype('float32')
    store('pasture',rgb+variation,h,.007,210+noise(43)*9-(h-90)*.12)


def wood():
    # Saw-cut planks: growth rings flow around elliptical knots and longitudinal checks.
    u=x/SIZE
    v=y/SIZE
    warp=.011*noise(5,3)+.002*noise(12,9)
    knot=np.zeros_like(x)
    for board in range(6):
        for cy in [pen.random(),pen.random()]:
            cx=(board+pen.uniform(.14,.86))/6
            dx=(u-cx+.5)%1-.5
            dy=(v-cy+.5)%1-.5
            radius=(dx/.019)**2+(dy/.052)**2
            influence=np.exp(-radius*.48)
            warp+=np.sign(dx)*influence*.012
            knot+=np.exp(-radius*3.2)
    rings=(.5+.5*np.cos(math.tau*(u+warp)*137))**7
    fiber=noise(780,38)
    seam=np.minimum((u*6)%1,1-(u*6)%1)
    joint=np.exp(-(seam/.0065)**2)
    checks=np.maximum(0,noise(420,7)-1.0)
    age=noise(38,7)
    value=190-24*rings-53*joint-35*knot-12*checks+7*fiber+6*age
    rgb=np.stack((value*1.04,value*.92,value*.74+4*age),axis=-1)
    h=137-24*rings-100*joint-37*knot-23*checks+7*fiber
    store('timber',rgb,h,.017,202+8*age+0.20*(170-h))


def concrete():
    pores=np.maximum(0,noise(570)-1.1)
    trowel=noise(15,9)
    h=100-30*pores+8*noise(390)+7*trowel
    value=195+7*trowel+5*noise(141)-18*pores
    store('concrete',np.stack((value+2,value,value-3),axis=-1),h,.017,None)


def automotive():
    global rng, pen
    rng=np.random.default_rng(81499)
    pen=random.Random(437)
    macro=noise(19)*.117+noise(43)*.078+noise(116)*.043+noise(460)*.030
    pits=noise(510)*.13+noise(110)*.081
    scratches=Image.new('L',(SIZE,SIZE))
    d=ImageDraw.Draw(scratches)
    for i in range(730):
        px,py=pen.randrange(SIZE),pen.randrange(SIZE)
        dx=pen.randint(3,55)
        d.line([(px,py),(px+dx,py+pen.randint(-7,7))],fill=pen.randint(35,180),width=1)
    Image.merge('RGB',(bytes_image(255*(.5+macro)),bytes_image(255*(.5+pits)),scratches)).save(DEST/'enamel_wear.png')
    atlas=Image.new('L',(2048,96))
    d=ImageDraw.Draw(atlas)
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',46)
    for x,label in [(55,'SOSNA  •  A/T'),(690,'RADIAL'),(1120,'SOSNA  •  A/T'),(1770,'M+S')]:
        d.text((x,16),label,fill=205,font=font,stroke_width=1)
    h=np.asarray(atlas).astype('float32')
    bevel=np.roll(h,1,0)-np.roll(h,-1,0)
    Image.merge('RGB',(atlas,bytes_image(128+bevel*.54),Image.new('L',atlas.size))).save(DEST/'tyre_stamp.png')


def granite():
    # Feldspar phenocrysts, dark mica and a light quartz vein cross a finer matrix.
    global rng
    rng = np.random.default_rng(47921)
    bed=noise(325)
    quartz=np.clip((noise(149)-.57)*2.1,0,1)
    mica=np.clip((-noise(470)-.90)*2.2,0,1)
    feldspar=np.clip((noise(93,143)-.91)*1.8,0,1)
    fold=.13*noise(4)+.034*noise(21)
    vein=np.exp(-((np.sin(math.tau*(x/SIZE+2*y/SIZE+fold)))/.078)**2)
    h=101+7*bed+9*quartz+11*feldspar-10*mica+8*vein
    v=116+14*bed+36*quartz-49*mica+27*feldspar+33*vein+6*noise(17)
    store('granite',np.stack((v+8*feldspar,v+1,v-3-7*feldspar),axis=-1),h,.022,None)


if __name__ == '__main__':
    asphalt()
    grass()
    wood()
    concrete()
    rgb,h=mineral(True)
    store('field_soil',rgb,h,.015,None)
    Image.merge('RGB',tuple(responses)).save(DEST/'surface_response.jpg',quality=92)
    automotive()
    granite()
