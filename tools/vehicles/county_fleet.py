"""Bake the two county passenger cars with Blender's headless Python."""
import math
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from geometry import Part, material, export, tau

chrome=material('Bright trim','bfc7bd',.82,.22)
rubber=material('Tyre rubber','282d2c',.02,.86)
seal=material('Weatherstrip','323b3a',.10,.66)
glass=material('County glazing','829b96',.12,.15,.46)
lens=material('Lamp lens','f6edce',.22,.19)
amber=material('Amber lens','d88436',.18,.23)
red=material('Stop lens','a33c36',.20,.23)
seat=material('Upholstery','6a584d',.02,.87)
rim=material('Wheel enamel','aaa99a',.58,.33)
ivory=material('Ivory roof','d5ceae',.33,.32)

def wheel(name,x,z):
    center=(x,.353,z)
    p=Part(name,center)
    sign=1 if x>0 else -1
    def revol(profile,mat):
        p.revolve(center,'x',[(sign*t,r) for t,r in profile],mat,56)
    revol([(-.093,.204),(-.109,.25),(-.104,.30),(-.081,.341),(-.060,.353),(.060,.353),(.085,.341),(.102,.31),(.113,.25),(.096,.204)],rubber)
    revol([(.096,.233),(.109,.231),(.108,.214),(.078,.193),(.073,.10),(.104,.066),(.097,.024),(.03,.024),(.032,.221)],rim)
    revol([(.109,.22),(.115,.219),(.115,.206),(.108,.204)],chrome)
    p.shaft((x+sign*.091,.353,z),(x+sign*.127,.353,z),.075,chrome,32,.062)
    for i in range(10):
        a=tau*i/10
        y=.353+.156*math.cos(a); k=z+.156*math.sin(a)
        p.shaft((x+sign*.080,y,k),(x+sign*.086,y,k),.022,seal,12)
    for i in range(5):
        a=tau*i/5
        y=.353+.091*math.cos(a);k=z+.091*math.sin(a)
        p.shaft((x+sign*.083,y,k),(x+sign*.102,y,k),.013,chrome,6)
    return p

def build(wagon):
    paint=material('Alder enamel' if wagon else 'Meridian enamel','719484' if wagon else '476e83',.42,.25)
    car=Part('Coachwork')
    front=-2.21; rear=2.24 if wagon else 2.15
    axle=1.30
    rings=[]
    for i in range(111):
        z=front+(rear-front)*i/110
        end=min(z-front,rear-z)
        w=.90-.117*max(0,1-end/.38)**2-.029*(abs(z)/2.3)**2
        top=1.015-.132*max(0,(-z-.82)/1.39)-.061*max(0,(z-.94)/1.30)
        arc=min(abs(z+axle),abs(z-axle))
        sill=.374+math.sqrt(max(0,.388**2-arc**2))
        half=[(.0,top),(.62*w/.90,top-.009),(.91*w,top-.043),(.982*w,top-.080),(w,top-.159),(w-.012,sill+.022),(w-.061,sill),(w-.14,sill+.015)]
        rings.append([(x,y,z) for x,y in half]+[(-x,y,z) for x,y in reversed(half[1:])])
    car.loft(rings,paint,True)
    upper_front=-.48; lower_front=-.96; upper_rear=1.57 if wagon else .78; lower_rear=1.84 if wagon else 1.36
    height=1.57 if wagon else 1.51
    top=.695; base=.817
    roof_rings=[]
    for z,spread,drop in [(upper_front-.08,.90,.034),(upper_front-.04,.98,.009),(upper_front,1,0),(upper_rear-.07,1,0),(upper_rear,.98,.008),(upper_rear+.052,.92,.026)]:
        roof_rings.append([(x*spread,y-drop,z) for x,y in [(-top,height-.040),(-top-.021,height-.012),(-top+.018,height+.017),(-.49,height+.043),(0,height+.052),(.49,height+.043),(top-.018,height+.017),(top+.021,height-.012),(top,height-.04)]])
    car.loft(roof_rings,ivory if wagon else paint,True)
    for z0,z1 in [(lower_front,upper_front),(lower_rear,upper_rear)]:
        corners=[(-base,.992,z0),(base,.992,z0),(top,height-.014,z1),(-top,height-.014,z1)]
        car.quad(corners,glass)
        car.path(corners+[corners[0]],.024,seal)
        car.path(corners[:2],.013,chrome)
    for s in [-1,1]:
        low=(s*base,.990); high=(s*top,height-.013)
        corners=[(*low,lower_front),(*high,upper_front),(*high,upper_rear),(*low,lower_rear)]
        car.quad(corners,glass)
        car.path(corners+[corners[0]],.025,paint)
        for z in ([.22,1.08] if wagon else [.18]):
            car.shaft((*low,z+.04),(*high,z),.039,seal)
        car.path([(*low,lower_front),(*low,lower_rear)],.014,chrome)
        for z in [-axle,axle]:
            points=[(s*.891,.371+.393*math.sin(a*math.pi/28),z+.393*math.cos(a*math.pi/28)) for a in range(29)]
            car.path(points,.011,chrome,8)
        for z in [.18,.95]:
            car.path([(s*.867,.926,z),(s*.9,.835,z+.015),(s*.888,.49,z+.023)],.006,seal,6)
            car.box((s*.899,.892,z-.09),(.024,.024,.125),chrome,.009)
        car.box((s*.892,.790,0),(.016,.022,2.50),chrome)
        car.path([(s*.77,1.002,-.70),(s*.925,1.052,-.67)],.02,chrome)
        car.box((s*.945,1.076,-.67),(.125,.085,.12),paint,.027)
        car.box((s*.945,1.076,-.603),(.096,.063,.008),chrome)
        for z in [-.11,.75]:
            car.box((s*.37,.91,z),(.47,.13,.41),seat,.052)
            car.box((s*.37,1.065,z+.183),(.47,.37,.103),seat,.043)
            car.box((s*.37,1.266,z+.18),(.25,.13,.10),seat,.039)
        car.path([(s*.64,.922,front+.16),(s*.62,.983,-1.15),(s*.62,1.002,-.93)],.006,chrome)
    car.box((0,.989,-.77),(1.54,.133,.28),seal,.064)
    car.path([(-.48+.165*math.cos(tau*i/28),1.095+.150*math.sin(tau*i/28),-.50-.038*math.sin(tau*i/28)) for i in range(29)],.014,seal,8)
    for z,s in [(front,-1),(rear,1)]:
        car.box((0,.555,z+s*.026),(1.72,.123,.14),chrome,.045)
        car.box((0,.565,z+s*.097),(1.43,.026,.008),seal)
        car.box((0,.60,z+s*.105),(.34,.101,.012),ivory)
    car.box((0,.766,front-.009),(.86,.194,.038),seal)
    for j in range(5):
        car.box((0,.686+j*.038,front-.033),(.84,.013,.012),chrome,.004)
    for s in [-1,1]:
        if wagon:
            car.box((s*.624,.77,front-.022),(.31,.17,.052),chrome,.019)
            car.box((s*.624,.77,front-.052),(.278,.142,.017),lens,.018)
        else:
            for x in [.514,.701]:
                car.shaft((s*x,.768,front+.008),(s*x,.768,front-.040),.094,chrome,32)
                car.shaft((s*x,.768,front-.042),(s*x,.768,front-.056),.077,lens,32,.071)
        car.box((s*.689,.637,front-.027),(.20,.045,.045),amber)
        car.box((s*.65,.785,rear+.012),(.322,.132,.029),red)
    if wagon:
        for x in [-.53,.53]:
            for z in [.00,1.21]:
                car.box((x,height+.08,z),(.045,.10,.079),chrome)
            car.path([(x,height+.12,-.12),(x,height+.12,1.35)],.018,chrome)
        for z in [.07,1.15]:
            car.box((0,height+.12,z),(1.07,.033,.062),seal)
    parts=[car]
    for side,x in [('L',-.805),('R',.805)]:
        for end,z in [('Front',-axle),('Rear',axle)]:
            parts.append(wheel(end+side,x,z))
    export(parts,'alder' if wagon else 'meridian')

build(False)
build(True)
