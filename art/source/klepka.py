"""Klepka, workshop lightweight. blender -b -t 2 -P art/source/klepka.py"""
from pathlib import Path
from math import sin, cos, pi, sqrt, atan2
import sys
import json
import bpy
import numpy as np
from mathutils import Vector as V

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from forge import (begin, tube, stud, hull, turned, panel, phalanx, hinge, conduit,
                   jack, steel, dark, black, silver, bronze, bake, pose_links,
                   pose, studio, out)

bpy.ops.wm.read_factory_settings(use_empty=True)
ochre,olive,edge,lens,iris,red='Ochre','Olive','Rim','Lens','Iris','Vermilion'
locations={'Head':(34,0,1879),'Torso':(0,0,1463),'Pelvis':(0,0,1100)}

def wire(points,r=3,mat=dark):
    for a,b in zip(points,points[1:]):
        tube(mat,a,b,r,8)

def rim(z,rx,ry,cx=0,h=4,mat=edge):
    hull(mat,[(z,rx,ry,cx),(z+h,rx,ry,cx)],.91,32)

def cap(point,normal,r):
    p=V(point)
    d=V(normal).normalized()
    for lo,hi,rad,mat in [(-9,2,1,black),(1,5,.88,bronze),(4,7,.7,steel)]:
        tube(mat,p+lo*d,p+hi*d,r*rad,24)
    stud(p+7*d,d,.28*r,True)

def cable(points,r=4):
    # Quadratic spans around a rounded control point.
    a,b,c=map(V,points)
    wire([a.lerp(b,t).lerp(b.lerp(c,t),t) for t in np.linspace(0,1,13)],r,black)
    for p,q in [(a,b),(c,b)]:
        tube(bronze,p,p+(q-p).normalized()*17,r*1.65)

begin('Head')
# Folded jaw with a narrow chin, broad temples and no mouth.
hull(ochre,[(-137,47,45,33),(-127,65,58,27),(-90,88,84,11),
            (-39,99,106,4),(24,108,109),(61,97,96)],.76,20)
hull(dark,[(-139,44,42,33),(-135,56,52,30)],.77)
for s in (-1,1):
    tube(black,(-15,96*s,-9),(-15,114*s,-9),43,24)
    cap((-15,114*s,-9),(0,s,0),37)
    wire([(43,99*s,-48),(58,81*s,-79),(65,47*s,-124)],2,bronze)
    stud((76,66*s,-82),(1,s,0),3.7)
    # Convex glass and three fine horizontal guards on each lamp.
    p=V((98,51*s,-8))
    d=V((1,.215*s,0)).normalized()
    u=V((-d.y,d.x,0))
    turned(dark,p-d*24,p+d*15,[(0,40),(.68,43),(.9,42),(1,38)],28)
    tube(bronze,p+d*12,p+d*19,36,32)
    tube(black,p+d*17,p+d*21,32,32)
    turned(lens,p+d*20,p+d*26,[(0,29),(.45,28),(1,23)],32)
    tube(iris,p+25*d,p+27*d,21,32)
    for z in (-13,0,13):
        mid=p+27*d+V((0,0,z))
        w=sqrt(32**2-z**2)
        wire([mid-u*w-d*6,mid-u*18,mid+u*18,mid+u*w-d*6],1.3,bronze)
    for a in range(4):
        t=(a+.5)*pi/2
        stud(p+15*d+u*(37*cos(t))+V((0,0,37*sin(t))),d,2.4)
# Rolled, shallow-dished steel brim with a dark underside and welt.
rim(29,128,121,-4,14,black)
hull(olive,[(30,181,173,3),(37,181,173,3),(50,145,143),(56,132,129),
            (85,123,122,-2),(119,102,101,-6),(133,82,82,-8),(138,58,57,-8)],.97,40)
hull(black,[(27,172,165,3),(30,181,173,3)],.97,40)
hull(edge,[(29,182,174,3),(34,183,175,3),(37,181,173,3)],.97,40)
rim(54,133,130,0,4,bronze)
rim(137,50,48,-8,3,steel)
for s in [-1,1]:
    stud((0,s*127,73),(0,s,.18),5,True)
    wire([(-15,130*s,55),(-15,117*s,97),(-15,84*s,132)],2,steel)

begin('Torso')
tube(black,(0,0,209),(31,0,341),61,24)
for i in range(6):
    z=246+i*15
    tube(steel if i%2 else dark,(15+i*3,0,z),(18+i*3,0,z+10),68,24)
tube(dark,(0,-312,180),(0,312,180),64,28)
# Pressed chest tapering to a separate corslet. Exposed narrow lumbar mechanism.
hull(ochre,[(-117,105,135,-14),(-95,116,151,-10),(21,146,183),
            (128,166,224),(175,156,232),(219,134,205),(253,100,134,3),(268,83,98,8)],.85,26)
hull(edge,[(-108,114,145,-11),(-102,115,146,-11)],.85,26)
hull(steel,[(-240,83,112,-15),(-209,94,124,-13),(-129,109,137,-13),(-92,105,140,-9)],.81)
hull(ochre,[(-221,95,124,-14),(-212,96,125,-14),(-133,112,143,-13),(-124,111,144,-13)],.81)
hull(dark,[(-225,93,123,-14),(-218,96,125,-14)],.81)
for s in [-1,1]:
    stud((76,s*72,-155),(1,s*.45,0),4,True)
    wire([(69,64*s,-208),(85,75*s,-127)],2,bronze)
tube(black,(0,0,-411),(0,0,-193),61,22)
for i in range(7):
    z=-346+18*i
    tube(dark,(0,0,z),(0,0,z+11),72,20)
for s in [-1,1]:
    tube(bronze,(0,s*224,180),(0,s*257,180),78,24)
    tube(black,(0,s*245,180),(0,s*274,180),73,24)
    jack((53,73*s,-361),(69,93*s,-171),18)
    conduit([(-65,s*55,-333),(-93,87*s,-233),(-114,103*s,-92)],10)
    cable([(-37,198*s,224),(-126,s*303,304),(-161,s*146,124)])
    wire([(60,116*s,-102),(82,158*s,10),(91,191*s,116),(94,189*s,170)],3,bronze)
    for x,y,z in [(79,111,-87),(93,151,15),(96,190,133),(94,138,237)]:
        stud((x,s*y,z),(.75,s,.08),5,True)
    panel(dark,[(-53,133,173,s*69-7,s*69+7),(67,156,208,s*68-9,s*68+9)],12,8)
# Folded central ridge, old paint stripes and slotted maintenance hatch.
wire([(95,0,-109),(145,0,17),(166,0,128),(156,0,175),(134,0,219)],2,edge)
for i in range(3):
    a=16+5*i
    panel(red,[(47,159,199,a,a+3),(87,167,215,a+3,a+6)],7,4)
for z in [69,91,113]:
    # Follow the convex forged chest instead of a circular approximation.
    def vent(h):
        k=(h-21)/107
        return [(5+(146+20*k)*cos(t)**.85,-(183+41*k)*sin(t)**.85,h)
                for t in np.linspace(.21,.56,10)]
    wire(vent(z),4,black)
    wire(vent(z+5),2,edge)
panel(steel,[(-83,144,167,147,213),(146,176,229,149,211)],27,18)
for i in range(7):
    z=-58+i*24
    panel(black,[(z,151+i*5,190,159,201),(z+14,153+i*5,190,159,201)],12,10)
    panel(steel,[(z+7,157+i*5,190,159,201),(z+16,152+i*5,190,159,201)],7,10)
# Exhaust, shorter return line, supports and loose signal leads.
for x,y,h,r in [(-192,158,514,20),(-209,99,409,13),(-175,202,355,10)]:
    wire([(-100,y*.62,-143),(x,y,-60),(x,y,h-12)],r,steel)
    tube(black,(x,y,h-20),(x,y,h),r*.85,20)
    for z in [-47,112,212,h-33,h-9]:
        tube(bronze if z<280 else dark,(x,y,z),(x,y,z+10),r*1.17,20)
    if r==20:
        for i in range(6):
            z=385+16*i
            tube(black,(x,y-21,z),(x,y+21,z),4,10)
for z in (101,206):
    phalanx(dark,(-68,104,z),(-198,163,z+9),12,16)
    tube(steel,(-199,84,z),(-178,216,z),11)
cable([(-190,172,310),(-282,344,-315),(-125,91,-106)],4)
cable([(-183,197,269),(-266,322,-125),(-135,132,42)],3)

begin('Pelvis')
hull(steel,[(-89,64,78),(-44,84,117),(8,95,148),(62,73,109)],.77)
tube(dark,(0,-182,0),(0,182,0),58,22)
cap((93,0,0),(1,0,0),43)
for s in [-1,1]:
    phalanx(ochre,(76,s*38,-37),(48,s*142,16),26,24)
    tube(bronze,(0,s*91,0),(0,s*109,0),71,22)

for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',301,1455),('Fore',301,1082.5),('Fist',301,885),
                     ('Thigh',174,855),('Shin',174,365),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    hinge(0,175,0,77,66,s)
    hull(ochre,[(58,67,53,0,s*15),(96,92,77,0,s*13),(168,106,90,0,s*10),
                (215,98,85,0,s*10),(256,68,61,0,s*8),(270,40,44,0,s*7)],.97,24)
    cap((0,99*s,171),(0,s,0),50)
    for x in [-1,1]:
        stud((x*66,s*74,173),(x,s,0),5)
    hull(steel,[(-152,39,38),(-34,55,48),(99,64,55)],.67,16)
    panel(ochre,[(-142,43,41,90*s-107,90*s+107),(28,63,54,90*s-104,90*s+104),
                 (82,72,61,90*s-92,90*s+92)],8,16)
    phalanx(dark,(16,s*52,46),(12,s*47,-49),6,10)
    jack((-47,-9*s,-134),(-59,-11*s,78),12)
    hinge(0,-175,0,49,55,s)
    begin('Fore'+side)
    tube(black,(0,0,-167),(0,0,198),32)
    hull(ochre,[(-142,33,38),(-103,41,42),(67,62,54),(133,62,55),(168,44,45)],.64,16)
    panel(steel,[(-114,42,46,90*s-28,90*s+28),(115,68,58,90*s-30,90*s+30)],10,6)
    jack((-41,-14*s,-124),(-63,-14*s,137),12)
    wire([(-53,24*s,115),(-82,24*s,106),(-68,24*s,-38),(-39,24*s,-51)],4,bronze)
    for z,r in [(-142,39),(-129,42),(126,60)]:
        tube(dark,(0,0,z),(0,0,z+9),r,16)
    for z,r in [(97,58),(-86,48)]:
        stud((0,r*s,z),(0,s,0),5)
    begin('Fist'+side)
    # Palm and curled digits inside a 149 mm glove. The little finger sits lower.
    hull(black,[(-49,40,62,-7),(-11,51,65,-5),(36,39,59),(66,31,42)],.58)
    tube(steel,(0,0,44),(0,0,67),45,20)
    panel(ochre,[(-20,67,74,108,252),(14,69,74,110,250),(51,48,57,121,239)],8,18)
    for i in range(4):
        y=s*(i-1.5)*35.5
        z=-54.5+(4 if i==3 else 0)
        digit=ochre+'_Finger'+str(i)
        phalanx(digit,(-48,y,z),(9,y,z),16,20)
        phalanx(digit,(15,y,z+1),(55,y,z+6),16,17)
        phalanx(digit,(56,y,z+8),(56,y,-14),16,16)
        phalanx(digit,(-50,y,z+5),(-53,y,-2),16,16)
        for x in [12,-46]:
            tube(dark,(x,y-17,z+2),(x,y+17,z+2),16)
            tube(silver,(x,y-17.5,z+2),(x,y+17.5,z+2),9,12)
        stud((-68,y,z+12),(-1,0,0),3)
    thumb=ochre+'_Thumb'
    phalanx(thumb,(15,-s*49,38),(51,-s*47,22),17,16)
    phalanx(thumb,(54,-s*46,18),(58,-s*12,18),16,15,(0,0,1))
    phalanx(thumb,(56,-s*7,16),(49,s*26,13),14,15,(0,0,1))
    tube(dark,(55,-s*14,16),(55,-s*4,16),13)
    stud((70,-s*28,18),(1,0,0),2.5)

    begin('Thigh'+side)
    hinge(0,245,0,67,66,s)
    hull(ochre,[(-202,56,52),(-118,67,62),(101,86,74),(169,81,73),(211,65,59)],.76,18)
    for h in [-136,137]:
        panel(steel,[(h,71 if h<0 else 89,66 if h<0 else 78,90*s-55,90*s+55),
                     (h+8,71 if h<0 else 89,66 if h<0 else 78,90*s-55,90*s+55)],10,12)
    panel(steel,[(-171,65,60,90*s-20,90*s+20),(155,86,75,90*s-19,90*s+19)],8,7)
    jack((-65,24*s,-183),(-84,27*s,171),13)
    for z,r in [(-151,60),(117,76)]:
        stud((0,s*r,z),(0,s,0),6,True)
    tube(dark,(0,0,-252),(0,0,-183),47)
    hinge(0,-245,0,69,64,s)
    panel(ochre,[(-295,77,67,-58,58),(-239,84,75,-72,72),(-181,67,69,-55,55)],11,14)
    begin('Shin'+side)
    hull(steel,[(-212,39,36,-9),(-153,41,39,-6),(117,59,57),(211,55,52)],.77)
    panel(ochre,[(-205,42,43,-113,113,-7),(-111,52,48,-114,114,-4),
                 (137,76,64,-125,125),(203,65,58,-115,115)],9,18)
    wire([(34,0,-193),(48,0,-104),(76,0,133),(65,0,195)],2,edge)
    for i in range(3):
        h=110-i*17
        panel(dark,[(h,77-i*2,69-i*2,s*49-17,s*49+17),
                    (h+6,78-i*2,69-i*2,s*49-17,s*49+17)],9,6)
    jack((-44,17*s,-201),(-63,28*s,187),14)
    for z,x,y in [(159,33,56),(-153,16,38)]:
        stud((x,s*y,z),(.5,s,0),4,True)
    hinge(0,-245,0,48,50,s)
    begin('Foot'+side)
    hull(black,[(-60,164,79,8),(-48,171,89,8),(-33,170,87,9)],.44,20)
    hull(steel,[(-39,171,88,9),(-29,169,86,9),(-18,145,75,3)],.49,20)
    hull(ochre,[(-28,132,83,45),(-6,124,80,48),(13,101,70,44),(37,62,61,19)],.54)
    hull(ochre,[(-31,49,79,-106),(2,46,69,-106),(28,29,53,-88)],.57)
    for y in [-54,54]:
        stud((113,y,-2),(.5,.4 if y>0 else -.4,1),4)
    for i in range(3):
        x=110-23*i
        tube(dark,(x,-54,13+i*5),(x,54,13+i*5),4,10)

# Seeded oxidation, worn paint and fine surface scoring.
rng=np.random.default_rng(92310)
n=1024
def grain(w,h):
    grid=rng.normal(size=(h,w))
    def interp(data,res):
        t=np.arange(n)*res/n
        k=t.astype(int)
        f=t-k
        return data[:,k]*(1-f)+data[:,(k+1)%res]*f
    return interp(interp(grid,w).T,h).T

coarse=grain(9,8)*.055+grain(26,21)*.052+grain(68,68)*.045
fine=grain(250,220)*.061+grain(n,n)*.054
runoff=grain(134,11)*.047+grain(385,34)*.035+grain(n,78)*.025
base=np.clip(.66+coarse*.68+fine*.62+runoff*.37,.24,.94)
rgb=np.stack([base*1.03,base,base*.943],axis=-1)
rust=np.clip((grain(54,19)*.36+grain(195,153)*.26-coarse-fine-.55)*1.8,0,.92)
rgb=rgb*(1-rust[:,:,None])+rust[:,:,None]*[.35,.17,.073]
rgb[base<.23]*=.42
for i in range(1290):
    x,y=rng.integers(0,n,2)
    a=rng.uniform(-.95,.95)+(pi/2 if i%3==0 else 0)
    t=np.arange(int(4+rng.exponential(24)))
    xx=(x+t*cos(a)).astype(int)%n
    yy=(y+t*sin(a)).astype(int)%n
    rgb[(yy-1)%n,xx]*=.54
    rgb[yy,xx]=rng.uniform(.57,.98)*np.array([1.,.96,.89])
pixels=np.ones((n,n,4),dtype='float32')
pixels[:,:,:3]=rgb
image=bpy.data.images.new('Oxidation',width=n,height=n)
image.pixels.foreach_set(pixels.clip(0,1).ravel())
image.update()
image.pack()

palette={ochre:((.293,.165,.082),.52,.51),olive:((.111,.108,.042),.38,.60),
         red:((.34,.041,.013),.25,.56),edge:((.285,.171,.071),.68,.37),
         steel:((.152,.099,.063),.57,.4),silver:((.369,.305,.198),.68,.31),
         bronze:((.21,.084,.023),.48,.5),dark:((.055,.046,.039),.56,.43),
         black:((.013,.011,.01),.2,.64),lens:((1,.435,.047),0,.2),iris:((1,.79,.27),0,.2)}
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name in [ochre,olive]:
        texture=mat.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image=image
        mix=mat.node_tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1
        mix.inputs[2].default_value=(*color,1)
        mat.node_tree.links.new(texture.outputs[0],mix.inputs[1])
        mat.node_tree.links.new(mix.outputs[0],shader.inputs['Base Color'])
    if name in [lens,iris]:
        shader.inputs['Emission Color'].default_value=(*color,1)
        shader.inputs['Emission Strength'].default_value=3
    materials[name]=mat
objects=bake(materials,locations,[ochre,olive,steel],.0012,1)
# Keep the brushed finish even around the sides of the helmet and greaves.
for ob in objects:
    part,mat,*_=ob.name.split('_')
    if mat not in [ochre,olive] or part.startswith(('Fist','Foot','Pelvis')):
        continue
    mesh=ob.data
    uv=mesh.uv_layers.active.data
    for face in mesh.polygons:
        if abs(face.normal.z)>.76:
            continue
        mid=atan2(face.center.y,face.center.x)
        for i in face.loop_indices:
            x,y,z=mesh.vertices[mesh.loops[i].vertex_index].co
            a=atan2(y,x)
            u=(a/(2*pi)+round((mid-a)/(2*pi)))*(2 if part=='Torso' else 1)
            uv[i].uv=(u+.29*part.endswith('L'),z*1.9+locations[part][2]*.0017)
bpy.ops.export_scene.gltf(filepath=str(out.parent/'klepka'/'klepka.glb'),export_format='GLB')
pose.update(json.loads((out/'klepka-rest.json').read_text()))
pose_links(objects)
# The GLB is in metres. Only the Godot fist socket is a scaled unit cube.
for side in ('L','R'):
    bpy.data.objects['Fist'+side].scale=(1,1,1)
bpy.data.objects['Torso'].scale=(1,1,.93)
studio('klepka.blend')
