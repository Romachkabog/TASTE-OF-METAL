"""blender -b -t 2 -P art/source/riveter.py. Millimetres, +X towards opponent."""
import bpy as b
from pathlib import Path
from math import sin, cos, pi
from mathutils import Vector
import numpy as np

out = Path(__file__).resolve().parent
b.ops.wm.read_factory_settings(use_empty=True)
groups = {}
def add(name, bevel=0):
    ob = b.context.object
    groups.setdefault(name, []).append(ob)
    b.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = ob.modifiers.new('Rolled edge', 'BEVEL')
        mod.width, mod.segments = bevel*.001, 3
        mod.harden_normals = True
        b.ops.object.modifier_apply(modifier=mod.name)
    return ob

def v(p):
    return Vector(p)*.001

def block(group, center, size, bevel=1, pitch=0):
    b.ops.mesh.primitive_cube_add(size=1, location=v(center), rotation=(0,pitch,0))
    b.context.object.dimensions = v(size)
    add(group, bevel)

def rod(group, a, end, r, sides=24, bevel=.5):
    d = v(end)-v(a)
    b.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r*.001, depth=d.length,
        location=(v(a)+v(end))*.5, rotation=d.to_track_quat('Z','Y').to_euler())
    add(group, bevel)

def shell(group, rows, bevel=2):
    # Sections from the rear seam around the temples to the face.
    verts, faces = [], []
    for z,back,front,w,flat in rows:
        corners=[(front,flat),(front-18,w*.93),(28,w),(back+30,w*.92),(back,w*.55)]
        verts.extend(v((x,y,z)) for x,y in corners+[(x,-y) for x,y in corners[::-1]])
    n=len(verts)
    for k in range(0,n-10,10):
        for j in range(10):
            i=k+j
            m=k+(j+1)%10
            faces.append((i,m,m+10,i+10))
    faces.extend([tuple(reversed(range(10))),tuple(range(n-10,n))])
    mesh=b.data.meshes.new(group)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    ob=b.data.objects.new(group,mesh)
    b.context.collection.objects.link(ob)
    b.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    b.context.view_layer.objects.active=ob
    add(group,bevel)

shell('Frame',[(-105,-83,63,78,40),(-29,-139,94,105,66),(64,-128,82,108,68),(108,-101,52,83,42)],6)
shell('Mask',[ (50,-122,146,121,99),(72,-121,136,121,94),(114,-97,78,107,79),(137,-63,30,83,62)],4)
shell('Mask',[(-133,46,119,65,49),(-105,-8,126,81,59),(-11,-68,142,116,94)],3)
block('Glass',(123,0,20),(16,202,61),7)
for z in [-9,49]:
    block('Rim',(137,0,z),(12,197,4),1.5)
for z in range(-130,-70,13):
    rod('Frame',(0,0,z),(0,0,z+9),63,32,1)
for s in [-1,1]:
    def p(x,y,z):
        return (x,y*s,z)
    block('Frame',p(53,106,17),(151,18,85),7)
    block('Mask',p(60,114,19),(143,12,77),5)
    rod('Rim',p(131,99,-10),p(135,102,50),4)
    for j in range(9):
        x,z=129-j*6,77+j*4.3
        rod('Rim',p(x,86-j*1.25,z),p(x+1.6,86-j*1.25,z+2),1.65,8,.2)
    for x,z in [(106,1),(107,39),(15,47),(-45,64)]:
        rod('Rim',p(x,117,z),p(x,124,z),4,8)
    for start,end,r,group in [(105,125,52,'Frame'),(125,132,46,'Brass'),(132,136,39,'Hydraulic'),
                               (136,140,34,'Brass'),(140,142,20,'Frame'),(142,146,13,'Hydraulic')]:
        rod(group,p(-32,start,8),p(-32,end,8),r,6 if r==13 else 40,1)
    for i in range(8):
        a=i*pi/4
        x,z=-32+28*cos(a),8+28*sin(a)
        rod('Frame',p(x,139,z),p(x,142,z),3,6)
    for j in range(4):
        rod('Frame',p(-85,99,-25+j*15),p(-105,90,-19+j*15),4)
    for y in [56,77]:
        rod('Frame',p(-51,y,-39),p(3,y,-124),10)
        rod('Hydraulic',p(-35,y,-65),p(3,y,-124),6)
        rod('Brass',p(-48,y,-42),p(-42,y,-51),12)
    rod('Frame',p(130,39,20),p(132,39,20),10)
    rod('Brass',p(132,39,20),p(134,39,20),5)
    rod('Optics',p(134,39,20),p(136,39,20),3.7)
    for x,y,z in [(141,85,-21),(126,46,-122),(138,83,61)]:
        rod('Rim',p(x-4,y,z),p(x+3,y,z),3,8)
    # Continuous beads along the seams on the crown.
    pts=[p(143,91,54),p(135,88,72),p(78,75,114),p(30,58,136),p(-63,45,136)]
    for a,c in zip(pts,pts[1:]):
        rod('Rim',a,c,2,8,.25)

# Seeded grit and oxidation on the plate only. UV islands stay with the mask.
rng=np.random.default_rng(1)
n=1024
def grain(scale):
    a=rng.standard_normal((n//scale,n//scale))
    return a.repeat(scale,0).repeat(scale,1)
noise=sum(grain(k)*.033 for k in (1,2,4,8,16))
rgb=np.full((n,n,4),1.,dtype=np.float32)
rgb[:,:,:3]=(.76+noise+grain(1)*.085)[:,:,None]
rgb[noise<-.155,:3]*=[1,.56,.27]
for i in range(470):
    x,y=rng.integers(0,n,2)
    a=rng.random()*6.28
    t=np.arange(rng.integers(2,42))
    rgb[(y+t*sin(a)).astype(int)%n,(x+t*cos(a)).astype(int)%n,:3]=[1,.9,.78]
img=b.data.images.new('Mill scale',width=n,height=n)
img.pixels.foreach_set(rgb.clip(0,1).ravel())
img.update()
img.pack()
palette={'Mask':(.41,.36,.33),'Hydraulic':(.35,.34,.31),'Frame':(.052,.057,.063),'Rim':(.35,.32,.28),
         'Brass':(.44,.228,.088),'Glass':(.012,.065,.038),'Optics':(1,.34,.03)}
root=b.data.objects.new('Riveter001',None)
b.context.collection.objects.link(root)
pivot=b.data.objects.new('MaskPivot',None)
b.context.collection.objects.link(pivot)
pivot.parent=root
pivot.location=v((-32,0,8))
for name,objects in groups.items():
    b.ops.object.select_all(action='DESELECT')
    for ob in objects:
        ob.select_set(True)
    b.context.view_layer.objects.active=objects[0]
    if len(objects)>1:
        b.ops.object.join()
    ob=b.context.object
    ob.name=name
    b.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if name in ['Mask','Glass','Rim']:
        ob.parent=pivot
        ob.location=-pivot.location
    else:
        ob.parent=root
    b.ops.object.mode_set(mode='EDIT')
    b.ops.mesh.select_all(action='SELECT')
    b.ops.uv.smart_project(island_margin=.003)
    b.ops.object.mode_set(mode='OBJECT')
    mat=b.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*palette[name],1)
    shader.inputs['Metallic'].default_value=.48
    shader.inputs['Roughness'].default_value=.23 if name=='Glass' else .51
    if name=='Mask':
        node=mat.node_tree.nodes.new('ShaderNodeTexImage')
        node.image=img
        mat.node_tree.links.new(node.outputs[0],shader.inputs['Base Color'])
    ob.data.materials.append(mat)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'riveter.blend'))
b.ops.export_scene.gltf(filepath=str(out.parent/'riveter'/'riveter.glb'),export_format='GLB',export_cameras=False)
