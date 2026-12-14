"""Run blender -b --python tools/vehicles/build.py after baking the gauge faces."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from geometry import Part, V, material, print_mat, export, math, tau, pi

paint=material('Truck enamel','ac6042',.26,.42)
cream=material('Ivory enamel','e4d7b6',.21,.39)
blue=material('Lagoon enamel','397e78',.32,.37)
rubber=material('Tyre rubber','282b29',0,.86)
tread=material('Raised rubber','393a34',0,.88)
black=material('Charcoal trim','272e2e',.08,.61)
steel=material('Machined alloy','bdc1b6',.58,.29)
grey=material('Gunmetal','555c58',.48,.46)
leather=material('Saddle vinyl','633f32',.03,.59)
piping=material('Upholstery welt','a48566',.06,.56)
glass=material('Pale windscreen','8fb5bd',.06,.18,.115)
mirror=material('Silvered mirror','abbfc2',.68,.18)
lamp=material('Prismatic glass','eee3b9',.18,.24)
amber=material('Amber lens','d98c36',.14,.3)
red=material('Garnet lens','963c31',.14,.31)
needle=material('Instrument orange','e9994c',.06,.37)
labels={s:print_mat(s) for s in ('speed','tach','bike','plate','badge','grille','bikebadge')}

def cross_panel(p,sections,mat):
    # Crown the sheet metal and roll the hem over a rounded shoulder.
    # The roof and hood keep their original outer limits and hinge locations.
    rings=[]
    for z,w,bottom,top in sections:
        lip=min(.09,w*.12)
        h=top-bottom
        outline=[(-w+lip,bottom),(w-lip,bottom)]
        shoulder=[(w-.34*lip,bottom+.055*h),(w,bottom+.21*h),
                  (w-.028*lip,bottom+.47*h),(w-.20*lip,bottom+.67*h),
                  (w-.62*lip,bottom+.79*h)]
        outline+=shoulder
        outline+=[(w*f,top-h*.17*f*f) for f in (.85,.64,.38,.16,0,-.16,-.38,-.64,-.85)]
        outline+=[(-x,y) for x,y in reversed(shoulder)]
        rings.append([(x,y,z) for x,y in outline])
    p.loft(rings,mat,True)

def tread_lug(p,c,side,angle,start,end,base,shoulder):
    # A siped, bevelled shoulder block wraps the tyre instead of intersecting it like a rod.
    x,y,z=c
    rings=[]
    for lift,inset in [(0,0),(.010,.001),(.014,.004)]:
        corners=[(start+inset,-.024),(end-inset,-.002),(end-inset,.023),(start+inset,.009)]
        ring=[]
        for width,advance in corners:
            r=base-shoulder*((width-start)/(end-start))+lift
            a=angle+advance/base
            ring.append((x+side*width,y+r*math.cos(a),z+r*math.sin(a)))
        rings.append(ring)
    p.loft(rings,tread)

def truck_wheel(p,c,side):
    x,y,z=c
    profile=[(-.153,.255),(-.160,.287),(-.164,.32),(-.157,.35),(-.143,.383),
             (-.123,.405),(-.102,.418),(-.080,.422),(0,.424),(.080,.422),(.102,.418),
             (.123,.405),(.143,.383),(.157,.35),(.164,.32),(.160,.287),(.153,.255)]
    p.revolve(c,'x',profile,rubber,96)
    for i in range(52):
        a=tau*i/52
        for sign in (-1,1):
            stagger=a+(.029 if sign>0 else 0)
            tread_lug(p,c,sign,stagger,.007,.063,.424,.001)
            tread_lug(p,c,sign,stagger+.047,.069,.128,.421,.017)
    p.revolve(c,'x',[(side*t,r) for t,r in [(.159,.321),(.165,.325),(.165,.328),(.161,.331)]],tread,96)
    p.revolve(c,'x',[(side*t,r) for t,r in [(.13,.221),(.148,.253),(.163,.265),(.174,.267),(.178,.26),(.168,.245),(.139,.225),(.114,.205),(.095,.071)]],cream,96)
    p.shaft((x+.08*side,y,z),(x+.113*side,y,z),.217,grey,72)
    p.shaft((x+.144*side,y-.210,z+.079),(x+.177*side,y-.221,z+.084),.009,rubber,12)
    for i in range(8):
        a=tau*i/8
        u=.166*math.cos(a); v=.166*math.sin(a)
        p.shaft((x+.115*side,y+u,z+v),(x+.126*side,y+u,z+v),.034,black,20)
    p.revolve(c,'x',[(side*t,r) for t,r in [(.115,.12),(.137,.129),(.176,.103),(.185,.080),(.18,.034)]],steel,80)
    p.shaft((x+.14*side,y,z),(x+.188*side,y,z),.08,steel,28)
    for i in range(6):
        a=tau*i/6
        u=.098*math.cos(a); v=.098*math.sin(a)
        p.shaft((x+.158*side,y+u,z+v),(x+.185*side,y+u,z+v),.015,grey,6)

def fender(p,side,z0,z1,center,top):
    r=.49; bottom=.48
    outline=[(z0,bottom),(center-r,bottom)]
    arch=[(center-r*math.cos(i*pi/40),.45+r*math.sin(i*pi/40)) for i in range(41)]
    outline+=arch+[(z1,bottom),(z1,top-.035),(z1-.06,top),(z0+.065,top),(z0,top-.04)]
    p.profile(outline,side*.80,side*.96,paint)
    p.path([(side*.968,y,z) for z,y in arch],.020,grey,8)
    p.box((side*.965,top-.095,(z0+z1)/2),(.026,.06,z1-z0-.04),cream,.009)
    p.box((side*.983,top-.137,(z0+z1)/2),(.013,.015,z1-z0-.05),steel,.003)

def make_pickup():
    body=Part('Body'); hood=Part('Hood',(0,1.25,-.83))
    door=Part('DriverDoor',(-.90,.90,-.76))
    gate=Part('Tailgate',(0,.82,2.32))
    brakes=Part('StopLenses')
    steering=Part('Steering',(-.43,1.27,-.42))
    parts=[body,hood,door,gate,brakes,steering]
    # The chassis spans the axles; the bed floor sits above the frame rails.
    for x in [-.58,.58]: body.box((x,.49,-.02),(.12,.17,4.35),grey)
    body.box((0,.63,-.05),(1.77,.25,1.75),paint,.042)
    body.box((0,.80,1.50),(1.68,.13,1.67),paint,.024)
    for i in range(13): body.box(((i-6)*.116,.876,1.52),(.048,.025,1.52),grey,.008)
    for side in (-1,1):
        fender(body,side,-2.31,-.80,-1.54,1.285)
        fender(body,side,.75,2.32,1.50,1.28)
        body.box((side*.707,.94,1.50),(.285,.24,.89),paint,.08)
        body.box((side*.88,1.29,1.52),(.20,.05,1.61),steel)
        body.box((side*.88,.52,-.035),(.20,.115,1.46),paint,.025)
        # Separate door skin, triangular quarter-light, belt and pull handle.
        panel=door if side<0 else body
        panel.profile([(-.775,.59),(.681,.59),(.71,1.31),(-.76,1.32)],side*.855,side*.959,paint)
        panel.box((side*.97,1.18,-.034),(.022,.061,1.43),cream)
        panel.box((side*.984,1.139,-.034),(.013,.015,1.42),steel,.004)
        panel.box((side*.975,1.26,.46),(.028,.075,.22),black,.014)
        panel.box((side*.997,1.279,.46),(.027,.036,.185),steel,.009)
        for z in [-.78,.7]:
            top_z=-.50 if z<0 else .646
            body.path([(side*.91,1.32,z),(side*.846,1.96,top_z)],.051,paint,8)
        # Keep the driver's sight lines to both side mirrors clear.
        divider=-.445 if side<0 else -.252
        panel.path([(side*.903,1.333,divider),(side*.85,1.925,divider+.04)],.016,steel,8)
        panel.quad([(side*.908,1.335,-.72),(side*.908,1.335,.65),(side*.848,1.917,.62),(side*.848,1.917,-.47)],glass)
        panel.path([(side*.938,1.41,-.54),(side*1.07,1.42,-.57),(side*1.104,1.51,-.57)],.024,steel)
        panel.box((side*1.11,1.54,-.58),(.209,.153,.089),black,.029)
        panel.box((side*1.11,1.54,-.53),(.181,.129,.012),mirror,.018)
        body.decal((side*.974,1.08,-.985),.29,.052,labels['badge'],'left' if side<0 else 'right')
        body.box((side*.73,.96,-1.61),(.17,.13,1.14),black)
    cross_panel(body,[(-.59,.806,1.942,2.015),(-.46,.901,1.935,2.058),(.58,.909,1.934,2.058),(.743,.843,1.935,2.016)],cream)
    body.quad([(-.851,1.34,-.792),(.851,1.34,-.792),(.804,1.921,-.515),(-.804,1.921,-.515)],glass)
    parked_wipers=Part("ParkedWipers")
    parts.append(parked_wipers)
    for x in [-.42,.39]:
        parked_wipers.path([(x-.14,1.34,-.815),(x+.13,1.39,-.786)],.011,black)
        parked_wipers.path([(x-.10,1.39,-.789),(x+.27,1.39,-.789)],.012,black)
    body.box((0,1.00,.712),(1.79,.65,.082),paint)
    body.box((0,1.92,.687),(1.74,.07,.07),paint)
    for x in [-.81,.81]: body.box((x,1.62,.692),(.11,.59,.071),paint)
    body.quad([(-.755,1.34,.705),(.755,1.34,.705),(.755,1.887,.705),(-.755,1.887,.705)],glass)
    body.box((0,.99,-.828),(1.59,.42,.074),black)
    cross_panel(hood,[(-2.33,.81,1.207,1.28),(-2.23,.843,1.219,1.32),(-1.06,.84,1.235,1.336),(-.834,.82,1.239,1.309)],paint)
    for x in [-.56,.56]:
        hood.path([(x,1.32,-2.22),(x*.91,1.342,-1.065)],.009,paint)
        hood.path([(x*.8,1.217,-2.23),(x*.32,1.223,-1.44),(x*.9,1.227,-.95)],.023,grey)
    # Recessed grille, headlamp bezels, reflector ribs and amber signals.
    body.box((0,.993,-2.307),(1.87,.423,.10),paint,.042)
    body.box((0,1.009,-2.368),(1.15,.297,.047),steel)
    body.box((0,1.009,-2.399),(1.086,.248,.021),black)
    for i in range(4): body.box((0,.913+i*.061,-2.419),(1.07,.014,.025),steel,.004)
    body.decal((0,1.012,-2.435),.37,.072,labels['grille'],'front')
    for s in [-1,1]:
        body.box((s*.735,1.035,-2.371),(.309,.245,.062),black,.027)
        body.box((s*.735,1.035,-2.408),(.278,.214,.035),steel,.018)
        body.box((s*.735,1.035,-2.431),(.245,.183,.022),lamp,.018)
        for i in range(7): body.box((s*.735+(i-3)*.031,1.035,-2.446),(.006,.16,.006),cream,.002)
        body.box((s*.735,.848,-2.389),(.229,.065,.044),amber,.009)
        brakes.box((s*.858,1.012,2.335),(.14,.285,.068),red,.017)
        body.box((s*.858,.884,2.376),(.123,.041,.016),lamp)
    for z in [-2.416,2.40]:
        body.box((0,.652,z),(1.98,.177,.163),steel,.048)
        for x in [-.56,.56]: body.box((x,.662,z+math.copysign(.082,z)),(.103,.145,.042),black)
    body.decal((0,.653,-2.507),.37,.098,labels['plate'],'front')
    body.decal((0,.653,2.49),.37,.098,labels['plate'])
    gate.box((0,1.046,2.303),(1.60,.475,.087),paint,.031)
    gate.box((0,1.19,2.353),(1.54,.063,.021),cream)
    gate.box((0,1.218,2.371),(.203,.051,.035),black)
    gate.decal((0,1.03,2.353),.45,.094,labels['grille'])
    for side in [-1,1]:
        for z,front in [(-1.54,True),(1.50,False)]:
            center=(side*.875,.437,z)
            name=('Front' if front else 'Rear')+('L' if side<0 else 'R')
            w=Part(name,center); truck_wheel(w,center,side); parts.append(w)
    # Ribbed vinyl bench, sculpted dashboard, wheel and two live instruments.
    body.box((0,.936,.18),(1.60,.173,.51),leather,.055)
    body.box((0,1.18,.448),(1.60,.44,.141),leather,.047)
    for i in range(16):
        x=(i-7.5)*.09
        body.path([(x,1.016,.005),(x,1.028,.32)],.004,piping,6)
        body.path([(x,1.052,.374),(x,1.354,.374)],.004,piping,6)
    body.box((0,1.225,-.70),(1.72,.16,.31),black,.049)
    body.box((0,1.305,-.71),(1.71,.045,.30),leather,.018)
    body.box((-.42,1.35,-.673),(.51,.21,.103),black,.034)
    for i,(x,name) in enumerate([(-.555,'speed'),(-.294,'tach')]):
        r=.091 if i==0 else .083
        body.revolve((x,1.355,-.614),'z',[(-.015,r),(.008,r),(.012,r*.94),(.003,r*.88)],steel,40)
        body.decal((x,1.355,-.608),r*1.78,r*1.78,labels[name])
        n=Part('SpeedHand' if i==0 else 'TachHand',(x,1.355,-.596))
        n.path([(x,1.348,-.596),(x,1.355+r*.65,-.596)],.0035,needle,6)
        parts.append(n)
    for i in range(7): body.box((.10+i*.037,1.24,-.537),(.021,.071,.019),grey,.004)
    body.box((.54,1.238,-.533),(.22,.038,.019),steel)
    body.shaft((-.43,1.19,-.60),(-.43,1.27,-.42),.038,grey)
    steering.revolve((-.43,1.27,-.42),'z',[(-.016,.175),(-.017,.196),(0,.207),(.017,.195),(.016,.175)],black)
    for a in [.15,pi-.15,-pi/2]:
        steering.shaft((-.43,1.27,-.418),(-.43+.185*math.cos(a),1.27+.185*math.sin(a),-.418),.015,steel)
    steering.box((-.43,1.27,-.40),(.121,.073,.043),leather,.020)
    body.path([(.05,.817,-.17),(.07,1.07,-.10)],.014,grey)
    body.box((.07,1.085,-.10),(.056,.05,.058),black,.014)
    export(parts,'fieldline')

def bike_wheel(w,c):
    x,y,z=c
    w.revolve(c,'x',[(-.041,.213),(-.052,.239),(-.044,.265),(-.025,.281),(.021,.281),(.045,.268),(.052,.240),(.04,.213)],rubber,80)
    w.revolve(c,'x',[(-.035,.199),(-.041,.213),(-.034,.221),(.034,.221),(.041,.213),(.035,.199)],steel,80)
    w.shaft((x-.052,y,z),(x+.052,y,z),.072,grey,28)
    for s in [-1,1]:
        w.shaft((x+s*.050,y,z),(x+s*.061,y,z),.061,steel,28)
        for i in range(18):
            a=tau*i/18+s*.087; b=a+s*.35
            w.shaft((x+s*.048,y+.064*math.cos(b),z+.064*math.sin(b)),(x+s*.022,y+.205*math.cos(a),z+.205*math.sin(a)),.0033,steel,6)
        w.revolve(c,'x',[(s*t,r) for t,r in [(.048,.23),(.054,.235),(.054,.239),(.048,.243)]],cream,64)
        w.revolve(c,'x',[(s*t,r) for t,r in [(.053,.038),(.066,.041),(.067,.045),(.053,.048)]],grey,32)
        w.shaft((s*.06,y,z),(s*.08,y,z),.023,grey,12)
        for i in range(6):
            a=tau*i/6
            yy=y+math.cos(a)*.053; zz=z+math.sin(a)*.053
            w.shaft((s*.06,yy,zz),(s*.066,yy,zz),.0055,black,6)
        for i in range(40):
            tread_lug(w,c,s,tau*i/40+.022*s,.002,.039,.275,.011)

def mudguard(p,cz,mat):
    rings=[]
    for i in range(49):
        a=(-76+152*i/48)*pi/180
        rings.append([(x,.28+r*math.cos(a),cz+r*math.sin(a)) for x,r in [(-.073,.294),(-.078,.313),(-.055,.33),(.055,.33),(.078,.313),(.073,.294),(.048,.313),(-.048,.313)]])
    p.loft(rings,mat,True)

def oval_shell(p,sections,mat):
    rings=[]
    for z,cy,w,h in sections:
        rings.append([(w*math.cos(i*tau/48),cy+h*math.sin(i*tau/48),z) for i in range(48)])
    p.loft(rings,mat,True)

def luggage(body):
    # Waxed canvas roll with folded end seams, two webbing belts and brass hardware.
    olive=material('Waxed canvas','7b8055',0,.84)
    welt=material('Waxed seams','434931',0,.78)
    brass=material('Brass fittings','d5a35b',.52,.38)
    c=(0,.835,.763)
    rings=[]
    for x,r in [(-.216,.078),(-.21,.098),(-.19,.111),(-.161,.118),(-.132,.111),
                (-.108,.104),(-.085,.11),(-.045,.116),(.03,.118),(.083,.11),
                (.108,.104),(.132,.111),(.164,.117),(.189,.112),(.211,.096),(.216,.078)]:
        rings.append([(x,c[1]+r*math.cos(a),c[2]+r*1.12*math.sin(a)) for a in
                      [i*tau/32 for i in range(32)]])
    body.loft(rings,olive,True)
    body.path([(-.089,.95,.777),(-.066,.978,.77),(.066,.978,.77),(.089,.95,.777)],.009,leather)
    for s in (-1,1):
        for r in (.038,.072):
            body.revolve(c,'x',[(s*x,t) for x,t in [(.215,r),(.22,r),(.22,r+.005),(.215,r+.005)]],welt,32)
        body.loft([[(s*x,c[1]+r*math.cos(i*tau/40),c[2]+r*1.12*math.sin(i*tau/40))
                    for i in range(40)] for x,r in [(.089,.113),(.094,.114),(.124,.114),(.129,.113)]],leather,True)
        x=s*.109
        body.box((x,.853,.891),(.052,.054,.009),brass)
        body.box((x,.853,.897),(.034,.033,.005),leather)
        body.box((x,.826,.899),(.008,.053,.006),brass)
        body.box((x,.757,.906),(.035,.117,.012),leather)

def make_moped():
    body=Part('Body'); fork=Part('Fork',(0,0,-.62))
    front=Part('Front',(0,.28,-.62)); back=Part('Rear',(0,.28,.67))
    bike_wheel(front,(0,.28,-.62)); bike_wheel(back,(0,.28,.67))
    slider=Part('Slider',(0,.28,-.62))
    stop=Part('BrakeLens'); head=Part('HeadLens')
    mudguard(slider,-.62,cream); mudguard(body,.67,cream)
    luggage(body)
    for part,cz in [(slider,-.62),(body,.67)]:
        for s in (-1,1):
            part.path([(s*.078,.28+.311*math.cos(i*.11),cz+.311*math.sin(i*.11))
                       for i in range(-12,13)],.0038,blue,6)
            part.path([(s*.082,.28,cz),(s*.082,.431,cz+.261)],.006,steel)
            part.shaft((s*.065,.28,cz),(s*.126,.28,cz),.015,steel,6)
    # Bent backbone, fork crown, swingarm and twin shocks.
    body.path([(0,.85,-.46),(0,.70,-.34),(0,.47,-.05),(0,.45,.28),(0,.77,.49)],.059,blue,16)
    for s in [-1,1]:
        body.path([(s*.09,.38,.12),(s*.117,.28,.67),(s*.09,.45,.21)],.024,grey)
        lo=V((s*.128,.30,.64)); hi=V((s*.127,.75,.49))
        body.shaft(lo,hi,.014,steel)
        body.shaft(lo.lerp(hi,.46),hi,.025,black)
        pts=[]
        for i in range(89):
            a=tau*i/11
            pts.append(lo.lerp(hi,.10+.64*i/88)+V((.029*math.cos(a),0,.029*math.sin(a))))
        body.path(pts,.0048,steel,6)
        body.path([(s*.11,.72,.24),(s*.11,.76,.53),(s*.09,.43,.20)],.025,blue)
        slider.shaft((s*.089,.28,-.62),(s*.089,.438,-.586),.028,grey)
        slider.shaft((s*.089,.427,-.589),(s*.089,.63,-.538),.019,steel)
        slider.shaft((s*.089,.42,-.591),(s*.089,.439,-.586),.031,steel)
        fork.shaft((s*.089,.54,-.56),(s*.089,.84,-.477),.035,blue)
        for i in range(5):
            y=.505+i*.011
            fork.shaft((s*.089,y,-.572+i*.002),(s*.089,y+.008,-.57+i*.002),.029,rubber)
    fork.box((0,.831,-.477),(.237,.057,.085),steel)
    # Rolled sides of the enamel tank and gold pinstriped knee indents.
    oval_shell(body,[(-.413,.73,.081,.070),(-.34,.754,.126,.112),(-.18,.764,.145,.114),(.028,.748,.131,.099),(.116,.729,.076,.064)],blue)
    body.shaft((0,.865,-.23),(0,.893,-.23),.038,steel,22)
    for s in [-1,1]:
        panel=[(-.337,.766),(-.298,.799),(-.219,.815),(-.095,.812),(.015,.786),
               (-.068,.735),(-.244,.723),(-.304,.739)]
        body.profile(panel,s*.104,s*.146,cream)
        body.path([(s*.147,y,z) for z,y in panel+[panel[0]]],.0035,piping,8)
        body.decal((s*.148,.767,-.15),.19,.041,labels['bikebadge'],'left' if s<0 else 'right')
        # Pressed side cover below the two-tone saddle.
        body.profile([(.123,.72),(.457,.72),(.339,.53),(.17,.55)],s*.071,s*.122,blue)
        for i in range(4):
            body.box((s*.122,.676-i*.03,.261),(.012,.012,.146-i*.017),grey)
        body.shaft((s*.119,.69,.377),(s*.132,.69,.377),.011,steel,6)
    oval_shell(body,[(.033,.857,.093,.025),(.125,.872,.148,.047),(.35,.884,.164,.063),(.55,.872,.143,.061),(.616,.863,.095,.037)],leather)
    for i in range(7):
        z=.16+i*.056
        body.path([(-.124,.893,z),(-.093,.924,z),(0,.945,z),(.093,.924,z),(.124,.893,z)],.0037,piping,6)
    # Exposed finned single, crankcase, intake and exhaust with chrome guard.
    body.shaft((-.128,.398,.075),(.128,.398,.075),.114,grey,28)
    body.shaft((-.137,.398,.075),(-.129,.398,.075),.092,steel,24)
    body.shaft((.13,.398,.075),(.146,.398,.075),.097,steel,24)
    for s in (-1,1):
        for i in range(8):
            a=i*tau/8
            y=.398+.08*math.cos(a); z=.075+.08*math.sin(a)
            body.shaft((s*.131,y,z),(s*.15,y,z),.0075,grey,6)
        body.revolve((0,.398,.075),'x',[(s*x,r) for x,r in [(.134,.036),(.153,.04),(.154,.052),(.134,.059)]],grey,32)
        body.shaft((s*.13,.398,.075),(s*.157,.398,.075),.024,blue,16)
        body.path([(s*.04,.688,-.11),(s*.089,.594,-.043),(s*.092,.548,.069),(s*.056,.502,.185)],.008,rubber)
    a=V((0,.422,.033)); b=V((0,.57,-.126))
    body.shaft(a,b,.072,grey,18)
    for i in range(8):
        t=i/9
        body.shaft(a.lerp(b,t),a.lerp(b,t+.044),.097-i*.0015,steel,12)
    body.path([(0,.567,-.131),(0,.603,-.155),(0,.636,-.148)],.013,cream)
    body.path([(0,.635,-.148),(.071,.649,-.12),(.085,.67,.02)],.007,black)
    body.path([(.067,.51,-.092),(.112,.48,-.192),(.151,.364,-.211),(.16,.284,-.15),(.16,.247,.15)],.020,grey)
    body.shaft((.161,.247,.135),(.174,.298,.69),.047,steel,24)
    body.shaft((.174,.298,.683),(.176,.303,.727),.029,black)
    for x in [-.15,.15]:
        body.shaft((x*.55,.328,.085),(x*1.35,.328,.085),.02,steel)
        body.shaft((x,.328,.085),(x*1.59,.328,.085),.028,rubber)
    body.profile([(.13,.272),(.17,.335),(.64,.348),(.74,.313),(.725,.26),(.64,.232)],-.115,-.153,blue)
    for s in [-1,1]:
        body.path([(s*.117,.63,.54),(s*.117,.715,.61),(s*.117,.715,.91),(s*.117,.66,.94),(s*.117,.63,.54)],.012,steel)
    for i in range(6): body.shaft((-.117,.715,.62+i*.054),(.117,.715,.62+i*.054),.0075,steel)
    body.box((0,.651,.923),(.16,.099,.085),black)
    body.box((0,.651,.962),(.148,.089,.023),steel)
    stop.box((0,.654,.977),(.132,.071,.032),red)
    for i in range(-4,5):
        stop.box((i*.013,.654,.993),(.004,.056,.006),red)
    for s in [-1,1]:
        body.shaft((s*.079,.66,.92),(s*.166,.66,.92),.011,black)
        body.shaft((s*.159,.66,.895),(s*.159,.66,.94),.034,grey,20)
        body.shaft((s*.159,.66,.94),(s*.159,.66,.962),.03,amber,20)
        fork.shaft((s*.06,.805,-.536),(s*.167,.805,-.536),.014,steel)
        fork.shaft((s*.16,.805,-.574),(s*.16,.805,-.516),.036,black,20)
        fork.shaft((s*.16,.805,-.598),(s*.16,.805,-.574),.032,amber,20)
        fork.box((s*.205,1.034,-.339),(.047,.063,.064),black)
        fork.box((s*.206,1.064,-.332),(.025,.013,.024),red if s>0 else steel)
        start=V((s*.225,1.03,-.33)); end=V((s*.337,1.008,-.278))
        for i in range(13):
            fork.shaft(start.lerp(end,i/13),start.lerp(end,(i+.5)/13),.0265,tread,16)
        fork.shaft(end,end+(end-start)*.07,.025,steel,16)
    # Sweep-back bars, levers, cable housings and round headlamp.
    fork.path([(-.32,1.012,-.286),(-.193,1.035,-.345),(-.12,.948,-.446),(.12,.948,-.446),(.193,1.035,-.345),(.32,1.012,-.286)],.014,steel)
    for s in [-1,1]:
        fork.shaft((s*.225,1.03,-.33),(s*.337,1.008,-.278),.024,rubber)
        fork.path([(s*.191,1.017,-.352),(s*.229,1.015,-.385),(s*.321,1.00,-.348)],.008,steel)
        fork.path([(s*.208,1.017,-.365),(s*.177,.928,-.453),(s*.13,.836,-.54),(s*.1,.687,-.52)],.004,black)
        fork.path([(s*.205,1.032,-.338),(s*.222,1.15,-.344),(s*.285,1.206,-.357)],.008,steel)
        fork.shaft((s*.285,1.23,-.369),(s*.285,1.23,-.341),.053,black,24)
        fork.shaft((s*.285,1.23,-.34),(s*.285,1.23,-.336),.047,mirror,24)
    fork.revolve((0,.85,-.56),'z',[(-.086,.072),(-.080,.087),(-.03,.095),(.038,.081),(.074,.05),(.08,.013)],blue)
    fork.shaft((0,.85,-.656),(0,.85,-.639),.083,steel,32)
    fork.revolve((0,.85,-.56),'z',[(-.10,.072),(-.10,.086),(-.092,.092),(-.076,.09),(-.076,.072)],steel)
    head.shaft((0,.85,-.662),(0,.85,-.653),.073,lamp,40)
    for i in range(-3,4):
        x=i*.016; h=math.sqrt(.072**2-x*x)
        fork.path([(x,.85-h,-.663),(x,.85+h,-.663)],.0024,cream,6)
    center=V((0,.952,-.458))
    up=V((0,.65,-.76)).normalized(); normal=V((0,.76,.65)).normalized()
    fork.shaft(center-normal*.035,center,.049,steel,28)
    fork.quad([center+normal*.002+V((x,0,0))+up*y for x,y in [(-.033,-.033),(.033,-.033),(.033,.033),(-.033,.033)]],labels['bike'])
    meter=Part('BikeHand',center+normal*.005)
    meter.path([center+normal*.005,center+normal*.005+up*.026],.0016,needle,6)
    export([body,fork,front,back,meter,slider,stop,head],'volna')

if '--moped-only' not in sys.argv:
    make_pickup()
if '--pickup-only' not in sys.argv:
    make_moped()
