"""Rebuild the original articulated mechanic: blender -b --python tools/character/build.py."""
import math
import sys
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/vehicles"))
from geometry import Part, material

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
def photographed(name, filename):
    m=material(name,"ffffff",rough=.91)
    tex=m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image=bpy.data.images.load(str(Path(__file__).with_name(filename)))
    m.node_tree.links.new(tex.outputs["Color"],m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
    return m

atlas=photographed("Weathered canvas and portrait","mechanic.jpg")
workwear=photographed("Faded denim and work boots","workwear.jpg")
sole = material("Boot tread", "302e2a", rough=.88)
glove = material("Saddle leather gloves", "a77b51", rough=.86)
seam = material("Buff topstitch", "b19a79", rough=.93)
welt = material("Seam shadow", "394347", rough=.95)
metal = material("Aged brass", "ad8953", metal=.67, rough=.42)
skin = material("Skin", "b38468", rough=.86)
parts = {}
parents = {}

def joint(name, anchor, parent=None):
    part = Part(name, anchor)
    parts[name] = part
    parents[name] = parent
    return part

def shell(part, rows, mat, project=None, sculpt=None, n=32):
    """rows: height, centre X/Z, horizontal and sagittal radii; seam lies on each side."""
    for back in (False, True):
        pts, uv, faces = [], [], []
        for j, (y, cx, cz, w, d) in enumerate(rows):
            for i in range(n+1):
                a = -math.pi/2 + math.pi*i/n + (math.pi if back else 0)
                sx, f = math.sin(a), math.cos(a)
                x, z = cx+w*sx, cz-d*f
                if sculpt:
                    z += sculpt(x,y,f)
                pts.append((x,y,z))
                if project:
                    px, py = project(j,sx,back)
                    uv.append((px/1536,1-py/1024))
                if i and j:
                    k = j*(n+1)+i
                    faces.append((k-n-2,k-1,k,k-n-1))
        first = len(part.vertices)
        part.append(pts,faces,mat,True)
        for k, coords in enumerate(uv):
            part.uv[first+k] = coords

def fabric(part, sections, front, back, sculpt=None, surface=atlas):
    def projection(j,sx,reverse):
        x,y,w = (back if reverse else front)[j]
        return x + (sx if reverse else -sx)*w, y
    shell(part,sections,surface,projection,sculpt)
    # Close articulated sleeve and trouser ends, which can be seen as joints bend.
    for j in (0,-1):
        y,x,z,w,d=sections[j]
        cap=[(x+w*math.sin(math.tau*k/48),y,z+d*math.cos(math.tau*k/48)) for k in range(48)]
        first=len(part.vertices)
        part.append(cap,[tuple(range(48)) if j==0 else tuple(reversed(range(48)))],surface)
        px,py,r=front[j]
        for k in range(48):
            part.uv[first+k]=((px+math.sin(math.tau*k/48)*r*0.65)/1536,1-(py+math.cos(math.tau*k/48)*2)/1024)


def rings(part,rows,mat,segments=24):
    part.loft([[(x+rx*math.sin(math.tau*i/segments),y,z+rz*math.cos(math.tau*i/segments))
                for i in range(segments)] for y,x,z,rx,rz in rows],mat,True)

def oval(part,c,r,mat):
    x,y,z=c
    rings(part,[(y+r[1]*math.sin(a),x,z,max(.0002,r[0]*math.cos(a)),max(.0002,r[2]*math.cos(a)))
                for a in [-1.56,-1.23,-.88,-.43,0,.43,.88,1.23,1.56]],mat)

# The reference sheet is projected separately on the front and back of each garment.
chest = joint("Chest",(0,.94,0))
rows = [(.865,.174,.118,.008),(.882,.205,.135,.006),(.91,.21,.139,.005),
        (.954,.203,.127,.006),(1.05,.206,.139,.006),(1.14,.20,.147,.008),
        (1.23,.217,.151,0),(1.32,.236,.153,0),(1.385,.24,.137,.004),
        (1.42,.206,.115,.008),(1.45,.143,.098,.004),(1.47,.089,.079,.003)]
fy=[985,976,947,900,771,665,556,451,379,345,302,267]
fw=[198,201,200,198,193,194,195,198,219,179,128,73]
by=[989,980,945,899,774,665,554,447,373,337,299,263]
bw=[200,203,202,199,196,192,194,201,227,183,120,74]
fabric(chest,[(y,0,z,w,d) for y,w,d,z in rows],list(zip([388]*12,fy,fw)),list(zip([1150]*12,by,bw)))

head=joint("Head",(0,1.47,0),"Chest")
# Jaw, cheek, brow, folded cap rim and knitted crown have distinct silhouettes.
profile=[(1.452,.040,.048,-.008,278,33,240,46),(1.468,.066,.071,-.011,267,59,237,59),
         (1.492,.085,.089,-.008,246,73,230,71),(1.515,.096,.105,-.003,226,76,223,78),
         (1.540,.102,.107,0,205,78,214,85),(1.560,.109,.111,0,189,78,211,89),
         (1.574,.111,.109,.002,177,79,208,92),(1.591,.112,.105,.004,163,78,203,94),
         (1.611,.109,.103,.005,146,77,199,98),(1.628,.112,.11,.004,132,79,195,97),
         (1.650,.117,.115,.005,115,89,174,99),(1.661,.121,.121,.007,106,94,152,100),
         (1.681,.122,.121,.007,90,95,133,98),(1.704,.117,.118,.009,70,91,105,95),
         (1.724,.109,.112,.010,53,85,80,87),(1.745,.092,.099,.011,38,72,56,74),
         (1.764,.063,.078,.012,21,49,32,49),(1.776,.028,.039,.013,13,22,18,24),
         (1.779,.002,.003,.013,11,2,12,2)]
def face_depth(x,y,f):
    if f<=0 or y>1.65: return 0
    def bump(x0,y0,wx,wy):
        return math.exp(-((x-x0)/wx)**2-((y-y0)/wy)**2)
    return f*f*(-.026*bump(0,1.563,.022,.019)-.014*bump(0,1.591,.014,.032)
                +.009*(bump(.044,1.611,.024,.014)+bump(-.044,1.611,.024,.014))
                -.006*bump(0,1.526,.042,.014))
fabric(head,[(y,0,z,w,d) for y,w,d,z,*_ in profile],
       [(384,p[4],p[5]*(0.86 if p[0]>1.70 else 1)) for p in profile],[(1150,p[6],p[7]*0.89) for p in profile],face_depth)
rings(head,[(1.417,0,.005,.066,.066),(1.494,0,.013,.072,.077)],skin)
for side in [-1,1]:
    oval(head,(side*.106,1.567,.007),(.018,.032,.018),skin)

pelvis=joint("Pelvis",(0,.925,0))
fabric(pelvis,[(.802,0,.01,.139,.091),(.826,0,.01,.151,.108),(.872,0,.01,.184,.128),(.916,0,.012,.188,.128),(.947,0,.009,.166,.113)],
       [(427,216,145),(427,196,154),(427,138,178),(427,65,161),(427,19,155)],
       [(1107,231,141),(1107,201,158),(1107,143,176),(1107,71,158),(1107,23,149)],surface=workwear)

for side,suffix in [(-1,"L"),(1,"R")]:
    x=side*.116
    def jeans(part,rows):
        front=[]; back=[]
        for y,_,_,w,d in rows:
            # The legs separate toward the ankle on the orthographic reference.
            height=max(0,min(1,(y-.164)/.76))
            front.append((426-side*(122-35*height),875-826*height, min(77,max(47,w*850))))
            back.append((1104+side*(120-32*height),891-834*height, min(75,max(48,w*850))))
        fabric(part,rows,front,back,surface=workwear)
    thigh=joint("Thigh"+suffix,(x,.915,0),"Pelvis")
    jeans(thigh,[(.493,x,-.016,.071,.077),(.529,x,-.018,.081,.090),
                 (.569,x,.002,.078,.088),(.63,x,.007,.084,.093),(.729,x,.009,.089,.109),
                 (.817,x,.01,.10,.118),(.89,x,.009,.086,.090),(.928,x,0,.058,.068)])
    thigh.path([(x+side*.083,.79,.011),(x+side*.081,.62,.01),(x+side*.073,.517,-.008)],.0018,welt,6)
    shin=joint("Shin"+suffix,(x,.517,-.01),"Thigh"+suffix)
    jeans(shin,[(.164,x,.02,.065,.067),(.182,x,.022,.079,.078),(.199,x,.02,.067,.067),
                (.225,x,.022,.075,.075),(.32,x,.023,.068,.078),(.403,x,.022,.083,.086),
                (.468,x,-.008,.076,.085),(.504,x,-.015,.082,.09),(.546,x,-.008,.066,.076)])
    boot=joint("Boot"+suffix,(x,.145,.012),"Shin"+suffix)
    rings(boot,[(.015,x,-.056,.082,.145),(.026,x,-.057,.086,.15),(.043,x,-.056,.085,.148)],sole)
    upper=[(.042,x,-.055,.084,.146),(.055,x,-.056,.085,.147),(.079,x,-.050,.082,.143),
           (.103,x,-.032,.078,.115),(.124,x,-.016,.072,.093),(.177,x,.014,.068,.069),(.205,x,.017,.067,.068)]
    fabric(boot,upper,[(426-side*126,py,w) for py,w in [(982,48),(974,48),(955,45),(932,40),(913,40),(888,38),(883,36)]],
           [(1105+side*122,py,w) for py,w in [(978,46),(973,47),(957,45),(941,45),(922,44),(910,40),(904,39)]],surface=workwear)
    sx=side*.228
    arm=joint("Arm"+suffix,(sx,1.381,.008),"Chest")
    data=[(1.083,.062,.069),(1.117,.076,.077),(1.151,.066,.069),(1.179,.073,.08),
          (1.268,.079,.091),(1.333,.087,.096),(1.371,.080,.086),(1.402,.059,.069),(1.416,.027,.035)]
    # Sleeve samples stay inside the outline at the elbow and shoulder.
    sample=[(108,626,55),(110,612,48),(117,580,52),(128,548,50),(140,490,40),
            (151,443,25),(157,416,17),(160,406,14),(164,402,8)]
    def sleeve_uv(records,back):
        return [(1536-p if back else p,y,w) for p,y,w in records]
    fabric(arm,[(y,sx+side*(1.381-y)*.07,.008,w,d) for y,w,d in data],
           sleeve_uv(sample,False),sleeve_uv(sample,True))
    ex=sx+side*.021
    fore=joint("Forearm"+suffix,(ex,1.104,.008),"Arm"+suffix)
    data=[(.842,.046,.048),(.852,.055,.057),(.878,.055,.058),(.885,.048,.052),
          (.9,.063,.063),(.927,.059,.059),(.993,.066,.069),(1.052,.071,.073),(1.118,.064,.065)]
    sample=[(48,975,34),(46,965,35),(48,936,35),(52,921,32),(49,897,36),(51,862,39),(62,801,43),(72,735,48),(82,677,49)]
    fabric(fore,[(y,ex,-.006,w,d) for y,w,d in data],sleeve_uv(sample,False),sleeve_uv(sample,True))
    hand=joint("Hand"+suffix,(ex,.85,-.006),"Forearm"+suffix)
    oval(hand,(ex,.815,-.014),(.044,.053,.041),glove)
    oval(hand,(ex-side*.034,.801,-.041),(.017,.036,.018),glove)
    for ridge in [-1,0,1]:
        hand.path([(ex+ridge*.014,.848,.016),(ex+ridge*.017,.811,.025)],.0019,seam,6)
    for k in range(4):
        oval(hand,(ex+(k-1.5)*.017,.781+abs(k-1)*.005,-.018),(.012,.036,.023),glove)

for name, part in parts.items():
    part.finalize()
    obj=bpy.data.objects[name]
    parent=parents[name]
    if parent:
        obj.parent=bpy.data.objects[parent]
        p=part.anchor-parts[parent].anchor
        obj.location=(p.x,-p.z,p.y)
dest=ROOT/"assets/character/mechanic.glb"
bpy.ops.export_scene.gltf(filepath=str(dest),export_format="GLB",export_animations=False,export_yup=True)
