"""Phantom, League middleweight. Run blender -b -t 2 -P art/source/phantom.py.
Local +X faces the opponent. +Y is the robot's left. No weapon or grip.
"""
from pathlib import Path
from math import sin, cos, pi, radians
import sys
import bpy
import numpy as np
from mathutils import Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge import (begin, skin, panel, hull, turned, tube, hinge, conduit, phalanx,
                   bake, pose_links, studio, out, silver, dark, black, steel, bronze)

bpy.ops.wm.read_factory_settings(use_empty=True)
plum, ink, edge, light, iris = 'Plum','Ink','Trim','Lens','Iris'
palette = {
    plum: ((.128,.061,.142),.44,.34), edge: ((.365,.254,.378),.54,.28),
    ink: ((.028,.021,.037),.43,.34), black: ((.014,.012,.019),.15,.59),
    dark: ((.067,.065,.082),.52,.38), steel: ((.19,.19,.218),.55,.33),
    bronze: ((.109,.086,.124),.52,.32), silver: ((.385,.39,.425),.59,.34),
    light: ((1,.012,.57),0,.22), iris: ((1,.46,.91),0,.18)
}

def bolt(p,w,r=5,metal=steel):
    p,w=V(p),V(w).normalized()
    turned(black,p-w*2,p+w*2,[(0,r*1.35),(1,r*1.15)],10)
    tube(metal,p+w,p+w*4,r,8)
    tube(black,p+w*3.8,p+w*4.3,r*.46,6)

def polar(a):
    t=radians(a)
    return V((cos(t),sin(t),0))

def point(rx,ry,a,z):
    x,y,_=polar(a)
    return V((x*rx,y*ry,z))

def strand(mat,points,r,n=8):
    for a,b in zip(points,points[1:]):
        tube(mat,a,b,r,n)

def band(mat,z0,z1,rx,ry,a,b,flare=0,bow=0,n=16):
    panel(mat,[(z0,rx+flare,ry+flare,a,b),(z1,rx,ry,a,b)],6,n,bow=bow)

def armour(z,step,rx,ry,a,b,count,flare=9,bow=0):
    # A rolled edge, raised rectangular silk loops and a return along each seam.
    n=max(8,count*2)
    band(plum,z,z+step+6,rx,ry,a,b,flare,bow,n)
    band(ink,z-2,z+4,rx+flare+1,ry+flare+1,a,b,1,bow,n)
    for i in range(count):
        fraction=(i+.5)/count
        t=a+(b-a)*fraction
        delta=(b-a)/count*.305
        v=z+bow*sin(pi*fraction)
        band(black,v+step*.23,v+step*.65,rx+flare*.6+4,ry+flare*.6+4,t-delta,t+delta,2,0,2)
        if i%2==0:
            strand(ink,[point(rx+flare+3,ry+flare+3,t,v+5),
                        point(rx+3,ry+3,t,v+step+6)],2.8,6)
    for t in (a,b):
        tube(edge,point(rx+flare,ry+flare,t,z),point(rx,ry,t,z+step+4),2.1,6)

begin('Head')
# Blackened metal bowl, ridges and crown button.
dome=[(39,142,146,-9),(74,136,138,-9),(117,119,123,-9),
      (144,91,97,-9),(160,49,53,-9),(164,23,26,-9)]
hull(ink,dome,1,40)
for a in range(0,360,18):
    strand(dark,[point(x,y,a,z)+V((dx,0,0)) for z,x,y,dx in dome],2.65)
tube(dark,(-9,0,163),(-9,0,169),25)
tube(steel,(-9,0,168),(-9,0,171),15)
# The rear skirt wraps round the ears but leaves a clear opening for the visor.
for z,rx,ry,start in [(-110,186,228,58),(-60,168,200,54),(-14,148,171,50)]:
    panel(ink,[(z,rx,ry,start,360-start,-16),(z+18,rx-8,ry-8,start,360-start,-16),
               (z+59,rx-23,ry-31,start-4,364-start,-13)],9,32,bow=16)
    panel(dark,[(z,rx+1,ry+1,start,360-start,-16),
                (z+5,rx,ry,start,360-start,-16)],4,32,bow=16)
    for a in [start+6,360-start-6,124,236]:
        bolt(point(rx-4,ry-5,a,z+13+16*sin(pi*(a-start)/(360-2*start)))-V((16,0,0)),polar(a),4)
hull(black,[(-124,72,74,9),(-78,109,108,11),(-30,127,120,14),
            (32,129,124,14),(70,111,118,10)],.54,28)
# Narrow cheek rims and separate jaw / chin, with a dark slit between them.
hull(steel,[(-145,49,56,39),(-128,80,74,34),(-99,102,90,25),(-83,111,101,21)],.58,20)
hull(dark,[(-86,108,99,19),(-72,120,112,16),(-44,127,119,15),(-38,126,118,15)],.54,20)
for s in (-1,1):
    tube(steel,(5,105*s,-18),(5,136*s,-18),47,20)
    tube(black,(5,136*s,-18),(5,143*s,-18),34,20)
    tube(edge,(5,142*s,-18),(5,145*s,-18),19,8)
    strand(silver,[(142,0,-38),(138,s*68,-35),(115,s*104,-20),(78,s*119,19)],3)
    strand(steel,[(130,0,-79),(131,s*58,-72),(100,s*97,-59),(74,s*110,-33)],4)
    phalanx(steel,(93,s*103,-14),(81,s*95,-72),9,15)
# Asymmetric optical cluster. A faceted socket, pink bezel and hot centre.
for y,z,r in [(48,3,33),(-25,13,11),(-62,4,10),(-35,-16,10)]:
    p=V((142-abs(y)*.075,y,z))
    w=V((1,y*.003,0)).normalized()
    turned(ink,p-15*w,p+5*w,[(0,1.38*r),(.72,1.38*r),(1,1.21*r)],24)
    tube(edge,p+4*w,p+7*w,r*1.14,24)
    turned(light,p+6*w,p+15*w,[(0,r),(.58,r*.98),(1,r*.69)],24)
    tube(iris,p+14*w,p+16*w,r*.67,24)
# Raised peak and small silver emblem.
panel(ink,[(15,192,163,-88,88,-6),(28,182,161,-90,90,-7),
           (60,142,146,-100,100,-9)],10,26,bow=18)
panel(steel,[(14,193,164,-88,88,-6),(19,191,164,-88,88,-6)],5,26,bow=18)
for a in (-60,-29,0,29,60):
    bolt(point(161,154,a,45+17*cos(radians(a)))-V((8,0,0)),polar(a),4,silver)
for s in (-1,1):
    strand(silver,[(139,0,76),(130,46*s,86),(122,43*s,116),(130,0,105)],2.6)
for z in [87,100]:
    tube(silver,(132,0,z),(143,0,z),8,12)
    tube(ink,(142,0,z),(144,0,z),3.7,10)

begin('Torso')
tube(black,(0,0,-295),(18,0,339),79,24)
for z in range(264,332,13):
    tube(dark,(18,0,z),(18,0,z+7),87,24)
tube(dark,(0,-318,177),(0,318,177),71,24)
hull(black,[(-278,113,146),(-190,121,161),(54,151,203),(191,141,192),(259,94,137)],.94)
for s in (-1,1):
    conduit([(72,s*144,247),(119,s*159,168),(128,s*171,89),(81,s*151,28)],21)
    conduit([(-69,s*132,248),(-133,s*131,158),(-136,s*98,95),(-92,s*101,32)],18)
    tube(steel,(11,s*212,176),(11,s*277,176),78,20)
    for i in range(4):
        tube(dark,(0,s*(206+i*17),176),(0,s*(215+i*17),176),86,24)
    for i in range(3):
        tube(dark,(136-i*4,s*(46+14*i),46),(75,s*(137+i*14),202),9,10)
        tube(steel,(141-i*5,s*(56+15*i),47),(137-i*6,s*(72+i*15),82),6,10)
        tube(ink,(-133,s*(38+17*i),69),(-83,s*155,190+i*11),11,10)
    phalanx(ink,(20,s*152,230),(7,s*225,218),66,51,(1,0,0))
    phalanx(steel,(147,s*10,74),(139,s*101,193),13,18,(1,0,0))
    phalanx(silver,(164,s*26,99),(152,s*76,164),6,7,(1,0,0))
    tube(dark,(144,s*12,114),(108,s*168,54),15)
    tube(dark,(-142,s*14,81),(-107,s*175,186),17)
    phalanx(steel,(-135,s*38,50),(-107,s*111,193),24,8,(1,0,0))
hull(steel,[(86,14,9,164),(100,19,24,164),(133,17,22,164)],.6,10)
hull(ink,[(94,10,5,176),(105,10,14,176),(126,10,14,176)],.6,10)
for z,r in [(255,139),(262,133),(272,117),(283,91)]:
    hull(dark,[(z,r,r*1.14),(z+10,r-7,r*1.14-5)])
armour(211,56,169,196,-56,56,12,10)
band(ink,241,278,163,186,-59,59,12)
band(edge,274,279,165,187,-59,59,1)
for a in [-44,-16,16,44]:
    bolt(point(171,193,a,259),polar(a),9,silver)
# Breastplate, segmented back and flexible waist.
for i in range(4):
    z=-223+i*69
    x,y=158+i*9,193+i*12
    band(plum,z,z+77,x,y,-84,84,-4,-10,28)
    band(ink,z-2,z+5,x-3,y-3,-84,84,-1,-10,28)
    for a in [-62,-32,-11,11,32,62]:
        bolt(point(x-2,y-2,a,z+22-10*cos(radians(a))),polar(a),5,dark)
    band(ink,z-2,z+77,x-10,y-4,86,274,-4,12,24)
    for s in (-1,1):
        for j in range(2):
            angle=180+s*(31+22*j)
            band(dark,z+22,z+45,x-4,y,angle-9,angle+9)
for i in range(4):
    z=-282+19*i
    hull(dark,[ (z,150,180,-5),(z+11,145,176,-5)],.8)
for i in range(8):
    z=-219+34*i
    x=-151-4*i
    hull(dark,[(z,17,28,x),(z+22,21,34,x),(z+28,17,28,x)],.48,12)
    bolt((x-21,0,z+14),(-1,0,0),6)
for i in range(6):
    band(steel,79+i*23,91+i*23,160-i*6,205-i*8,161,199,4)

begin('Pelvis')
hull(black,[(-126,87,108),(-39,139,201),(79,139,196),(122,125,155)],.65)
for z in (44,71,98):
    hull(dark,[(z,151,204),(z+19,147,200)],.65)
for s in (-1,1):
    tube(dark,(0,106*s,0),(0,187*s,0),94)
    phalanx(plum,(157,s*6,72),(138,s*91,81),22,14,(1,0,0))
for i in range(4):
    for a,b in [(-38,-2),(2,38),(43,112),(117,177),(183,243),(248,317)]:
        armour(-3-43*i,43,156+10*i,219+17*i,a,b,4 if b-a<40 else 6,14,-4)

locations={'Head':(34,0,1938),'Torso':(0,0,1490),'Pelvis':(0,0,1100)}
for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',319,1495),('Fore',319,1122.5),('Fist',319,925),
                     ('Thigh',174,855),('Shin',174,365),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    hinge(0,175,0,89,82,s)
    hinge(0,-175,0,74,78,s)
    tube(black,(0,0,-169),(0,0,177),58,20)
    for a in range(0,360,60):
        tube(steel,point(56,56,a,-139),point(56,56,a,155),11,10)
    for z in (-111,-62,61,97):
        tube(dark,(0,0,z),(0,0,z+24),71)
    hull(ink,[(165,102,98,0,12*s),(237,98,91,0,11*s),(272,66,61,0,6*s)],.72)
    hull(plum,[(254,89,82,0,9*s),(270,74,69,0,5*s),(277,54,49)],.8)
    # Left sode hangs lower. The right exposes the drives of the striking arm.
    for i in range(6 if s==1 else 4):
        armour(173-i*47,49,106+i*3,109+i*7,90*s-96,90*s+96,10,13,16)
    for a in range(0,360,90):
        band(ink,-143,-83,76,75,a-34,a+34,4)
        bolt(point(80,79,a,-119),polar(a),4)
    band(dark,-213,-156,82,83,123,237,2,11)
    begin('Fore'+side)
    tube(black,(0,0,-135),(0,0,190),46)
    for a in range(0,360,45):
        tube(steel,point(54,54,a,-109),point(62,62,a,124),9)
        tube(dark,point(58,58,a,-38),point(62,62,a,111),12)
    for z,r in [(-126,65),(-93,69),(-14,75),(79,79),(116,72)]:
        tube(dark,(0,0,z),(0,0,z+15),r,20)
        tube(steel,(0,0,z+8),(0,0,z+12),r+1,20)
    for a in range(0,360,60):
        bolt(point(65,65,a,-118),polar(a),4)
    for a in ([0,60,120,180] if s==1 else [-137,-91,-45]):
        width=28 if s==1 else 14
        panel(plum if s==1 else ink,[(-98,69,68,a-width+6,a+width-6),
              (-31,85,83,a-width,a+width),(72,88,87,a-width,a+width),
              (113,76,76,a-width+3,a+width-3)],8,9)
        for z,r in [(-57,79),(58,87)]:
            bolt(point(r,r,a,z),polar(a),4)
        if s<0:
            for z in range(-65,98,22):
                band(dark,z,z+8,88-abs(z-20)*.13,87-abs(z-20)*.13,a-12,a+12)
    begin('Fist'+side)
    # 171.5 mm contact cube, scaled uniformly with the installed glove.
    shell=plum if s==1 else silver
    hull(black,[(-48,44,63,-7),(-15,50,73,-2),(26,47,70),(59,42,45)],.54)
    tube(dark,(0,0,40),(0,0,83),49)
    for z in [46,63]:
        tube(steel,(0,0,z),(0,0,z+9),54)
    panel(shell,[(-33,74,83,99,261),(4,78,85,99,261),(36,72,76,112,248),
                 (55,52,55,123,237)],8,16)
    for i in range(4):
        y=s*(i-1.5)*41
        lift=5 if i==3 else 0
        z=-63.75+lift
        digit=shell+'_Finger'+str(i)
        phalanx(digit,(-53,y,z),(14,y,z),18,22)
        phalanx(digit,(22,y,z+1),(64,y,z+4),18,20)
        phalanx(digit,(65,y,z+7),(65,y,-18),18,19)
        phalanx(digit,(-58,y,z+5),(-65,y,-10),18,17)
        phalanx(dark,(58,y,-29),(50,y,-3),16,14)
        tube(ink,(13,y-19,z),(13,y+19,z),17)
        tube(steel,(13,y-19.5,z),(13,y+19.5,z),11)
        tube(ink,(-52,y-19,z+4),(-52,y+19,z+4),18)
        bolt((-78,y,z+20),(-1,0,0),3)
    thumb=shell+'_Thumb'
    tube(ink,(33,39*-s,26),(33,74*-s,26),21)
    tube(steel,(33,73*-s,26),(33,76*-s,26),14)
    phalanx(thumb,(19,-s*56,43),(60,-s*55,17),20,19)
    phalanx(thumb,(62,-s*54,14),(65,-s*13,12),18,18,(0,0,1))
    phalanx(thumb,(65,-s*9,11),(56,s*31,9),16,16,(0,0,1))
    tube(ink,(63,-s*15,12),(64,-s*6,12),16)
    bolt((80,-s*35,14),(1,0,0),2.6)
    begin('Thigh'+side)
    tube(black,(0,0,245),(0,0,-245),62)
    for a in range(0,360,60):
        tube(steel,point(64,64,a,-211),point(64,64,a,196),14)
        tube(dark,point(64,64,a,-65),point(64,64,a,177),20)
    for z in [-162,-98,82,145]:
        tube(dark,(0,0,z),(0,0,z+22),88,20)
    hinge(0,-245,0,86,92,s)
    for a in range(0,360,90):
        panel(ink,[(-165,84,86,a-26,a+26),(-106,94,94,a-33,a+33),
                   (102,92,94,a-24,a+24)],7,10)
        bolt(point(94,94,a,-102),polar(a),5)
        tube(steel,point(95,94,a,-67),point(93,92,a,85),4)
    panel(dark,[(-301,82,91,-47,47),(-236,110,110,-49,49),(-180,91,93,-36,36)],10,14,bow=-9)
    for t in [-36,36]:
        bolt(point(109,109,t,-238),polar(t),6)
    for w in [0,1,2]:
        band(ink,-264+w*14,-256+w*14,107,111,-24,24,1,0,8)
    tube(ink,(0,s*96,-245),(0,s*107,-245),54,24)
    tube(steel,(0,s*106,-245),(0,s*110,-245),30,16)
    tube(dark,(0,s*109,-245),(0,s*114,-245),23,12)
    bolt((0,s*113,-245),(0,s,0),11,silver)
    for i in range(5):
        a,b=(-35,119) if s==1 else (-135,-17)
        armour(85-i*61,62,107+4*i,106+i*4,a,b,11,11,-11)
    begin('Shin'+side)
    tube(black,(0,0,-235),(0,0,241),53,18)
    for a in range(0,360,60):
        tube(steel,point(54,54,a,-220),point(64,64,a,208),11)
        tube(dark,point(59,59,a,-165),point(64,64,a,102),15)
    for z,r in [(-207,67),(-145,76),(52,89),(123,85),(151,77)]:
        tube(dark,(0,0,z),(0,0,z+23),r,20)
        tube(steel,(0,0,z),(0,0,z+5),r+1,20)
    for a in [-49,0,49]:
        panel(plum,[(-197,77,78,a-15,a+15),(-99,94,89,a-23,a+23),
                   (59,119,99,a-23,a+23),(128,106,91,a-20,a+20)],9,9,bow=12)
        for z,x,y in [(-97,94,89),(64,119,99)]:
            bolt(point(x,y,a,z),polar(a),5)
    for i in range(3):
        armour(59-i*52,52,98-6*i,95-4*i,78,282,12,8)
    hinge(0,-244,0,53,70,s)
    begin('Foot'+side)
    for x in range(-150,151,50):
        hull(black,[(-60,23,99,x),(-44,24,107,x)],.39,12)
    hull(dark,[(-46,185,111),(-33,185,114),(-17,181,108),(5,151,99)],.47)
    hull(ink,[(-23,173,104),(10,154,99),(63,79,80,-13)],.61)
    hull(plum,[(-22,62,108,122),(9,59,103,116),(32,49,88,99)],.57)
    hull(plum,[(-23,43,99,-139),(17,42,90,-131),(49,25,76,-112)],.58)
    for i in range(2):
        x=68-i*41
        hull(steel,[(-9,19,109,x),(26+i*15,21,98,x),(45+i*16,17,76,x-12)],.58)
    for y in [-54,-18,18,54]:
        tube(ink,(174,y,3),(130,y,32),3)
    for x in (-123,112):
        bolt((x,104*s,-7),(0,s,0),6)

# Cool, brushed lacquer. One shared tile on the rolled plates.
rng=np.random.default_rng(9234)
n=512
value=rng.normal(.81,.075,(n,n))
for size in [8,32,128]:
    layer=rng.normal(0,.044,(size,size))
    t=np.arange(n)*size/n
    ix=t.astype(int)
    f=t-ix
    layer=layer[:,ix]*(1-f)+layer[:,(ix+1)%size]*f
    value+=layer[ix,:]*(1-f[:,None])+layer[(ix+1)%size,:]*f[:,None]
for i in range(420):
    x,y=rng.integers(0,n,2)
    d=np.arange(rng.integers(2,27))
    line=(y+np.round(d*rng.uniform(-.45,.45)).astype(int))%n
    value[line,(x+d)%n]=1
    value[(line-1)%n,(x+d)%n]*=.68
pixels=np.ones((n,n,4),dtype='float32')
pixels[:,:,:3]=value[:,:,None]
image=bpy.data.images.new('Brushed',width=n,height=n)
image.pixels.foreach_set(pixels.clip(0,1).ravel())
image.update()
image.pack()
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name in [plum,ink,steel]:
        texture=mat.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image=image
        mix=mat.node_tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1
        mix.inputs[2].default_value=(*color,1)
        mat.node_tree.links.new(texture.outputs[0],mix.inputs[1])
        mat.node_tree.links.new(mix.outputs[0],shader.inputs['Base Color'])
    if name in [light,iris]:
        shader.inputs['Emission Color'].default_value=(*color,1)
        shader.inputs['Emission Strength'].default_value=2.2
    materials[name]=mat
objects=bake(materials,locations,[plum,ink,steel],.00145,1)
bpy.ops.export_scene.gltf(filepath=str(out.parent/'phantom'/'phantom.glb'),export_format='GLB')
pose_links(objects)
studio('phantom.blend')
