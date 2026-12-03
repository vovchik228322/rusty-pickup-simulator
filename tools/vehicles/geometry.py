"""Mesh authoring helpers. Coordinates are expressed in the game's Y-up frame."""
import math
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

BASE = Path(__file__).resolve().parent
DEST = BASE.parents[1] / "assets/vehicles"
pi = math.pi
tau = math.tau
V = Vector

def color(s):
    v=[int(s[i:i+2],16)/255 for i in (0,2,4)]
    return [c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4 for c in v]

def material(name,hexcolor,metal=0,rough=.52,alpha=1):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color(hexcolor),1)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    p.inputs['Alpha'].default_value=alpha
    m.diffuse_color=(*color(hexcolor),alpha)
    return m

def print_mat(name):
    m=material(name,'FFFFFF',0,.52)
    tex=m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(BASE/'print'/(name+'.png')))
    m.node_tree.links.new(tex.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    return m

class Part:
    def __init__(self,name,anchor=(0,0,0)):
        self.name=name
        self.anchor=V(anchor)
        self.vertices=[]; self.faces=[]; self.styles=[]; self.materials=[]; self.uv={}
    def append(self,points,faces,mat,smooth=False,uv=None):
        start=len(self.vertices)
        self.vertices.extend(V(p)-self.anchor for p in points)
        if mat not in self.materials: self.materials.append(mat)
        for i,face in enumerate(faces):
            absolute=[start+j for j in face]
            if uv: self.uv.update({j:t for j,t in zip(absolute,uv)})
            self.faces.append(absolute)
            self.styles.append((self.materials.index(mat),smooth if isinstance(smooth,bool) else smooth[i]))
    def finalize(self):
        def blender(p): return (p.x,-p.z,p.y)
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata([blender(v) for v in self.vertices],[],self.faces)
        for m in self.materials: mesh.materials.append(m)
        uv=mesh.uv_layers.new()
        for f,(mi,smooth) in zip(mesh.polygons,self.styles):
            f.material_index=mi; f.use_smooth=smooth
            for j in f.loop_indices:
                idx=mesh.loops[j].vertex_index
                p=self.vertices[idx]
                uv.data[j].uv=self.uv.get(idx,(p.x*.7+p.z*.31,p.y*.83+p.z*.42))
        bm=bmesh.new(); bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(mesh); bm.free()
        obj=bpy.data.objects.new(self.name,mesh)
        obj.location=blender(self.anchor)
        bpy.context.collection.objects.link(obj)
    def loft(self,rings,mat,smooth=False):
        n=len(rings[0]); k=len(rings)
        faces=[list(reversed(range(n)))]
        for j in range(k-1):
            for i in range(n):
                b=j*n; h=(i+1)%n
                faces.append((b+i,b+h,b+n+h,b+n+i))
        faces.append(list(range((k-1)*n,k*n)))
        self.append(sum(rings,[]),faces,mat,[False]+[smooth]*(len(faces)-2)+[False])
    def box(self,c,size,mat,bevel=.012):
        x,y,z=c; w,h,d=[v/2 for v in size]
        r=min(bevel,w*.75,h*.75,d*.75)
        rings=[]
        for yy,inset in [(-h,r*.65),(-h+r,0),(h-r,0),(h,r*.65)]:
            W=w-inset; D=d-inset; R=min(r,W*.8,D*.8)
            rings.append([(x+a,y+yy,z+b) for a,b in [(-W+R,-D),(W-R,-D),(W,-D+R),(W,D-R),(W-R,D),(-W+R,D),(-W,D-R),(-W,-D+R)]])
        self.loft(rings,mat)
    def profile(self,outline,x0,x1,mat):
        self.loft([[(x,y,z) for z,y in outline] for x in (x0,x1)],mat)
    def shaft(self,a,b,r,mat,n=16,r2=None):
        a=V(a); b=V(b); axis=(b-a).normalized()
        u=axis.cross(V((0,1,0)) if abs(axis.y)<.8 else V((0,0,1))).normalized()
        v=axis.cross(u)
        self.loft([[pt+rad*(u*math.cos(i*tau/n)+v*math.sin(i*tau/n)) for i in range(n)] for pt,rad in [(a,r),(b,r if r2 is None else r2)]],mat,True)
    def path(self,points,r,mat,n=10):
        for a,b in zip(points,points[1:]): self.shaft(a,b,r,mat,n)
    def revolve(self,center,axis,profile,mat,n=48):
        """Closed surface of revolution from (axial distance, radius) sections."""
        x,y,z=center
        pts=[]
        for t,r in profile:
            for i in range(n):
                a=tau*i/n; u=r*math.cos(a); v=r*math.sin(a)
                pts.append((x+t,y+u,z+v) if axis=='x' else (x+u,y+v,z+t))
        faces=[]
        for j in range(len(profile)):
            k=(j+1)%len(profile)
            for i in range(n):
                h=(i+1)%n
                faces.append((j*n+i,j*n+h,k*n+h,k*n+i))
        self.append(pts,faces,mat,True)
    def quad(self,points,mat):
        self.append(points,[(0,1,2,3)],mat,uv=[(0,0),(1,0),(1,1),(0,1)])
    def decal(self,c,w,h,mat,side='back'):
        x,y,z=c
        vec={'back':(1,0,0),'front':(-1,0,0),'left':(0,0,1),'right':(0,0,-1)}[side]
        self.quad([V(c)+V(vec)*a+V((0,b,0)) for a,b in [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]],mat)

def export(parts,name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for p in parts: p.finalize()
    bpy.ops.export_scene.gltf(filepath=str(DEST/(name+'.glb')),export_format='GLB',export_yup=True,export_animations=False)
