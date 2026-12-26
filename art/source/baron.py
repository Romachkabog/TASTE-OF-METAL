"""Workshop heavyweight. From the project root: blender -b -t 2 -P art/source/baron.py.
One rigid link per drive. Millimetres, X forward, Y left, Z up.
"""
from pathlib import Path
from math import sin, cos, radians, pi, atan2
import sys
import json
import bpy
import numpy as np
from mathutils import Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge import (begin, skin, ring, hull, panel, tube, turned, stud, jack, conduit,
                   phalanx, bake, pose_links, studio, out, pose, steel, silver,
                   bronze, black, dark)

bpy.ops.wm.read_factory_settings(use_empty=True)
iron, rim, soot, lens, iris = 'Iron', 'Lip', 'Scale', 'Lens', 'Iris'
rng=np.random.default_rng(907)
locations={'Torso':(0,0,1490),'Pelvis':(0,0,1100),'Head':(34,0,1938)}

def radial(a):
    t=radians(a)
    return V((cos(t),sin(t),0))

def polar(rx,ry,a,z,y=0):
    w=radial(a)
    return V((rx*w.x,ry*w.y+y,z))

def fastener(p,normal,r=6):
    p,w=V(p),V(normal).normalized()
    turned(bronze,p-w*3,p+w*2,[(0,r*1.52),(1,1.33*r)],14)
    tube(black,p+w*1.7,p+w*3,r*1.14,14)
    tube(rim,p+w*2,p+w*5,r,6)
    tube(dark,p+w*4.8,p+w*5.2,.53*r,6)

def line(mat,pts,r,n=7):
    for a,b in zip(pts,pts[1:]):
        tube(mat,a,b,r,n)

def weld(pts,r=2):
    # Broken beads along a gas-cut seam.
    for a,b in zip(pts,pts[1:]):
        tube(bronze,a,b,r*1.4,6)
        tube(rim,V(a).lerp(V(b),.06),V(a).lerp(V(b),rng.uniform(.61,.95)),r*1.5,7)

def collar(z,r,h,mat,y=0,n=28):
    tube(mat,(0,y,z),(0,y,z+h),r,n)

def barrel(bottom,top,r0,r1,y=0,seam=145):
    # Long rolled plates with rubbed rims and one longitudinal join.
    hull(iron,[(bottom,r0-5,r0-5,0,y),(bottom+7,r0,r0,0,y),
               (top-12,r1,r1,0,y),(top-4,r1-3,r1-3,0,y),
               (top,r1-10,r1-10,0,y)],1,36)
    collar(bottom-3,r0-4,9,dark,y)
    collar(bottom+4,r0+1,4,rim,y,36)
    collar(top-7,r1-2,4,steel,y,36)
    def pt(t,a,off=0):
        r=r0+(r1-r0)*t+off
        return polar(r,r,a,bottom+(top-bottom)*t,y)
    line(black,[pt(.025,seam),pt(.958,seam)],3)
    weld([pt(.035+i*.058,seam+3,1) for i in range(17)],1.65)
    for t in [.10,.46,.88]:
        for a in [seam-5,seam+9]:
            fastener(pt(t,a),radial(a),4.3)
    for t in [.08,.91]:
        for a in [seam-92,seam+92,seam+178]:
            stud(pt(t,a),radial(a),4.4)

def axle(z,y,r,length,s):
    def p(d): return (0,y+d*s,z)
    tube(black,p(-length),p(length),r,28)
    for a,b,k,mat in [(.69,.85,.98,dark),(.84,.92,.89,bronze),
                      (.92,1,.92,steel),(.99,1.05,.73,black),
                      (1.04,1.13,.58,iron),(1.12,1.18,.27,dark)]:
        tube(mat,p(length*a),p(length*b),k*r,24)
    fastener(p(length*1.17),(0,s,0),r*.13)
    for i in range(6):
        a=i*pi/3
        stud((r*.81*cos(a),p(length)[1],z+r*.81*sin(a)),(0,s,0),4)

begin('Head')
# Two-piece furnace mask. A single recessed slit leaves only the two hot eyes visible.
hull(black,[(-118,87,77),(-62,91,92),(48,98,97),(71,94,94)],.86,28)
hull(iron,[(-127,80,81,21),(-118,100,98,17),(-100,107,107,13),
           (-48,104,104,12),(-16,99,98,8),(-9,92,96,7)],.82,32)
hull(steel,[(-128,80,81,21),(-123,92,92,20),(-120,95,96,18)],.82,32)
hull(dark,[(-14,101,100,7),(-8,100,99,7),(-5,94,96,7)],.82,32)
# Brim shaped like the rolled end of a cut pipe.
def helmet_loop(z,rx,ry,bow):
    return [(x+1,y,z+bow*max(0.,x/rx)**2) for x,y,_ in ring(z,rx,ry,exp=.91,n=40)]
skin(iron,[helmet_loop(*row) for row in [
    (1,111,104,24),(8,115,107,23),(79,112,105,6),(90,103,99,4),
    (102,75,72,1),(107,45,43,0)]])
skin(rim,[helmet_loop(0,112,105,24),helmet_loop(4,115,107,24)])
skin(black,[helmet_loop(-3,107,102,23),helmet_loop(1,111,105,24)])
for s in (-1,1):
    tube(dark,(0,s*92,-48),(0,s*113,-48),41,18)
    tube(iron,(0,s*111,-48),(0,s*119,-48),33,18)
    fastener((0,s*117,-48),(0,s,0),9)
    fastener((95,s*57,-99),(.88,.52*s,0),4)
    line(dark,[(86,70*s,-113),(86,74*s,-75),(86,62*s,-34),(80,62*s,-12)],2)
    p=V((92,s*44,6))
    w=V((1,.29*s,0)).normalized()
    tube(black,p-13*w,p+5*w,16,24)
    tube(bronze,p+4*w,p+8*w,12.5,22)
    tube(lens,p+7*w,p+11*w,9.3,22)
    tube(iris,p+10*w,p+12*w,5.6,20)
    fastener((56,93*s,30),(.52,.89*s,0),4)
for a in [0,135,222]:
    weld([polar(115,106,a,30+6*i) for i in range(10)],1.1)
for z in [-93,-85,-77]:
    panel(soot,[(z,110,110,-6,6,12),(z+3,110,110,-6,6,12)],4,6)

begin('Torso')
# Neck, shoulder cross-shaft and short intake bellows behind the helmet.
tube(black,(0,0,180),(24,0,369),91,32)
tube(soot,(0,-347,164),(0,347,164),98,28)
for s in [-1,1]:
    def shoulder(d): return (0,d*s,161)
    for a,b,r,mat in [(230,271,120,dark),(270,293,134,iron),(292,304,129,bronze),
                      (303,321,121,black),(320,333,119,steel)]:
        tube(mat,shoulder(a),shoulder(b),r,28)
    for i in range(8):
        t=i*pi/4
        stud((110*cos(t),294*s,161+110*sin(t)),(0,s,0),7)
    a=V((-38,81*s,258))
    b=V((-52,247*s,232))
    tube(black,a,b,85,24)
    for i in range(9):
        tube(steel if i in (0,1,7) else dark,a.lerp(b,i/9),a.lerp(b,(i+.62)/9),87-i,24)
    conduit([(72,s*66,316),(93,s*104,289),(95,s*127,241)],17)
    phalanx(iron,(-18,s*252,216),(0,s*250,276),54,39,(1,0,0))
# Compound curved breastplate. The centre arches over the exposed ram assembly.
def breast(z,rx,ry,bow,extra=0):
    pts=ring(z,rx,ry,exp=.77,n=56)
    return [(x*(1+extra/rx),y*(1+extra/ry),z+bow*(1-abs(y/ry)**1.6)) for x,y,_ in pts]
skin(iron,[breast(*row) for row in [
    (-195,185,272,59),(-183,197,284,59),(-154,199,288,57),
    (165,206,293,53),(237,201,286,54),(250,193,278,54)]])
skin(rim,[breast(-188,193,281,59),breast(-182,199,286,59)])
skin(bronze,[breast(-198,183,270,59),breast(-192,190,278,59)])
skin(dark,[breast(-208,175,259,59),breast(-197,185,268,59)])
skin(steel,[breast(245,198,283,54),breast(251,194,279,54)])
# Inspection rivets, a repair strap and corner patch. Leave the main field clear.
def front(y,z,dx=0):
    t=max(0,min(1,(z+154)/319))
    rx,ry=199+7*t,288+5*t
    return V((rx*(1-abs(y/ry)**(2/.77))**(.77/2)+dx,y,z))
for y in [-231,-181,-135,-83,-41,41,83,135,181,231]:
    for z in [220+52*(1-abs(y/286)**1.6),-156+58*(1-abs(y/286)**1.6)]:
        p=front(y,z,(-6 if z>0 else 0))
        w=V((1,y/440,0)).normalized()
        tube(dark,p-4*w,p+2*w,7.4,9)
        tube(soot,p+1*w,p+3*w,4.7,8)
for y in [-246,247]:
    line(dark,[front(y,z) for z in [-164,-39,117,206]],2.6)
    weld([front(y-4,z) for z in range(-154,222,16)],1.65)
for y,z,r in [(-189,177,16),(-204,16,21),(210,-49,12)]:
    p=front(y,z)
    w=V((1,y/400,0)).normalized()
    tube(soot,p-6*w,p+4*w,r*1.48,18)
    tube(steel,p+3*w,p+9*w,r*1.22,18)
    fastener(p+9*w,w,r*.73)
line(bronze,[front(-204,23,1),front(-189,178,1)],5)
line(steel,[front(-204,23,3),front(-189,178,3)],3)
weld([front(179,-100+12*i,1) for i in range(8)],2)
weld([front(179+11*i,-16,1) for i in range(6)],2)
# Recessed rear service door and exhaust louvres.
panel(dark,[(-111,216,287,145,215),(204,223,295,145,215)],25,24)
panel(iron,[(-102,220,287,147,213),(196,227,295,147,213)],11,24)
for i in range(7):
    z=10+i*22
    panel(black,[(z,229,294,155,205),(z+16,230,294,155,205)],15,16)
    panel(steel,[(z+7,237,301,155,205),(z+19,228,294,155,205)],5,16)
for a in [151,209]:
    for z in [-77,3,167]:
        fastener(polar(226,293,a,z),radial(a),7)
# Telescoping abdomen, copper lines, power cylinders and flexible spine.
collar(-378,83,275,black)
for z in range(-327,-150,22):
    collar(z,98,12,dark)
for s in [-1,1]:
    for x in [-82,85]:
        jack((x,105*s,-345),(x,120*s,-134),34)
        for z in [-267,-236,-204,-172]:
            tube(dark,(x,114*s,z),(x,114*s,z+12),40,20)
    conduit([(77,s*167,-147),(91,s*170,-223),(75,s*151,-286),(68,s*98,-335)],14)
    line(bronze,[(97,s*148,-153),(109,s*149,-241),(100,s*110,-312)],5)
    tube(steel,(-114,s*59,-165),(-106,s*66,-328),12)
    phalanx(dark,(100,60*s,-191),(101,53*s,-295),18,14)

    conduit([(10,218*s,-174),(35,204*s,-232),(39,184*s,-289),(20,116*s,-346)],19)
    jack((126,77*s,-341),(149,99*s,-176),17)
    conduit([(115,155*s,-181),(135,154*s,-240),(146,116*s,-291),(120,60*s,-310)],9)
    line(bronze,[(148,124*s,-222),(157,84*s,-246),(157,44*s,-249)],4)
    for z in range(-202,-145,14):
        tube(steel,(136,99*s,z),(136,99*s,z+8),37,20)
    for z in [-329,-272]:
        phalanx(dark,(114,-81*s,z),(114,0,z),16,21)
        fastener((131,56*s,z),(1,0,0),6)
jack((123,0,-316),(123,0,-154),29)
for z in range(-234,-155,16):
    tube(soot,(122,0,z),(122,0,z+10),43,20)

begin('Pelvis')
hull(soot,[(-125,79,81),(-71,123,128),(-8,127,162),(80,99,134)],.69)
tube(black,(0,-182,0),(0,182,0),83,24)
for s in [-1,1]:
    tube(dark,(0,s*75,0),(0,s*164,0),93,24)
    tube(steel,(0,s*95,0),(0,s*108,0),96,24)
    phalanx(iron,(94,23*s,-66),(88,114*s,-9),25,25)
    jack((-89,45*s,-54),(-92,143*s,27),18)
for x0,x1,r,mat in [(110,133,66,dark),(131,140,58,iron),(140,145,48,bronze),
                     (144,150,44,black),(148,156,33,steel),(155,160,20,dark)]:
    tube(mat,(x0,0,-13),(x1,0,-13),r,24)
fastener((158,0,-13),(1,0,0),12)

for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',345,1495),('Fore',345,1122.5),('Fist',345,925),
                     ('Thigh',174,855),('Shin',174,365),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    # Thick outer shoulder cup, with its bearing concentric to the joint.
    axle(175,0,96,81,s)
    tube(black,(0,0,-169),(0,47*s,172),78,24)
    for z in range(-150,95,25):
        collar(z,84,16,dark,(z+149)*.133*s)
    for z,r,h in [(-117,90,14),(-97,95,47),(-45,94,12),(-24,91,16)]:
        collar(z,r,h,steel if h==14 else soot,13*s)
    hull(iron,[(15,111,86,0,52*s),(25,119,94,0,52*s),(201,122,98,0,55*s),
               (235,112,94,0,55*s),(253,88,84,0,54*s),(261,64,69,0,52*s)],.79,28)
    hull(rim,[(16,114,89,0,52*s),(22,119,94,0,52*s)],.79,28)
    for x in [-1,1]:
        phalanx(dark,(x*114,21*s,39),(x*118,23*s,208),11,7)
        for z in (51,183):
            fastener((x*119,22*s,z),(x,0,0),6)
    for z in [46,191]:
        for y in [55,101]:
            fastener((117 if y==55 else 110,y*s,z),(1,s*.28,0),5)
    line(soot,[(0,146*s,22),(0,154*s,204),(0,143*s,242)],3)
    weld([(7,151*s,z) for z in range(32,208,14)],1.9)
    # Scalloped arm bearing with a short concertina sleeve at the elbow.
    axle(-175,0,78,79,s)
    for z in (-164,-147,-130):
        collar(z,84,7,steel if z==-147 else dark,4*s)
    for a in range(0,360,45):
        fastener(polar(95,95,a,-72,13*s),radial(a),4.5)
    panel(iron,[(-91,96,96,-45,45,0,13*s),(-55,96,96,-45,45,0,13*s)],6,10)
    begin('Fore'+side)
    collar(-138,68,335,black)
    for z in [98,118,139,159]:
        collar(z,79,12,dark)
    barrel(-110,161,106,108,0,114*s)
    # The long outside lip runs past the wrist piston.
    panel(iron,[(-159,108,108,90*s-107,90*s+107),(-93,106,106,90*s-109,90*s+109)],9,25)
    panel(dark,[(-163,108,108,90*s-106,90*s+106),(-156,109,109,90*s-107,90*s+107)],8,25)
    for z in [-127,-114,115]:
        collar(z,86,11,steel)
    weld([polar(108,108,-38*s+s*i*5,106-i*4) for i in range(18)],1.55)
    for a in range(0,360,60):
        fastener(polar(107,107,a,-89),radial(a),4)

    begin('Fist'+side)
    # 194 mm envelope. Each digit has its own three plates on a dark core.
    hull(black,[(-62,56,81,-11),(-18,65,84,-10),(34,54,76),(76,51,59)],.53)
    collar(41,63,45,dark)
    collar(68,67,13,steel)
    panel(iron,[(-31,85,96,101,259),(19,90,96,103,257),(46,78,81,116,244),
                (67,62,69,124,236)],9,22)
    for i in range(4):
        y=s*(i-1.5)*46
        z=-71+(5 if i==3 else 0)
        digit=iron+'_Finger'+str(i)
        phalanx(digit,(-62,y,z),(11,y,z),21,26)
        phalanx(digit,(22,y,z+1),(72,y,z+6),21,22)
        phalanx(digit,(73,y,z+8),(73,y,-19),21,21)
        phalanx(digit,(-66,y,z+5),(-70,y,-6),21,21)
        phalanx(dark,(68,y,-35),(59,y,-2),19,15)
        for x,r in [(16,21),(-62,20)]:
            tube(black,(x,y-22,z+3),(x,y+22,z+3),r,16)
            tube(steel,(x,y-22.6,z+3),(x,y+22.6,z+3),r*.62,12)
        fastener((-88,y,z+19),(-1,0,0),4)
        tube(dark,(-87,y,-14),(-83,y,21),5,8)
    thumb=iron+'_Thumb'
    tube(soot,(38,-43*s,30),(38,-85*s,30),23)
    tube(steel,(38,-83*s,30),(38,-88*s,30),16)
    phalanx(thumb,(20,-s*64,48),(66,-s*62,27),23,22)
    phalanx(thumb,(71,-s*59,23),(75,-s*16,22),21,20,(0,0,1))
    phalanx(thumb,(73,-s*9,19),(63,s*34,16),19,19,(0,0,1))
    tube(black,(73,-s*19,21),(72,-s*5,21),18)
    fastener((91,-s*35,22),(1,0,0),3)

    begin('Thigh'+side)
    axle(232,0,90,85,s)
    collar(-232,71,448,black)
    for z in [-174,-153,-130,139,179]:
        collar(z,84,14,dark)
    barrel(-118,205,107,117,0,94*s)
    panel(steel,[(-114,109,109,56*s-13,56*s+13),(169,118,118,56*s-11,56*s+11)],7,8)
    for z,r in [(-98,110),(72,116),(151,118)]:
        fastener(polar(r,r,56*s,z),radial(56*s),5)
    axle(-245,0,96,99,s)
    # Armoured circular kneecap with recessed concentric steel races.
    def cap(x0,x1,r,mat):
        tube(mat,(x0,0,-245),(x1,0,-245),r,32)
    cap(41,81,99,soot)
    cap(76,95,98,iron)
    cap(94,103,85,steel)
    cap(100,109,78,black)
    turned(iron,(104,0,-245),(147,0,-245),
           [(0,75),(.26,75),(.62,63),(.89,42),(1,21)],32)
    for i in range(6):
        a=i*pi/3
        fastener((91,90*cos(a),-245+90*sin(a)),(1,0,0),4)

    begin('Shin'+side)
    collar(-235,71,457,black)
    for z in [-205,-186,128,150,171]:
        collar(z,79,12,dark)
    barrel(-177,132,100,111,0,113*s)
    for x in [-1,1]:
        jack((57*x,81*s,-187),(59*x,96*s,157),13)
    for z,r in [(-156,103),(107,113)]:
        for a in [-36,36]:
            fastener(polar(r,r,a,z),radial(a),5)
    axle(-245,0,64,79,s)
    begin('Foot'+side)
    # Broad iron sabatons over a flat segmented sole.
    for x in range(-180,181,60):
        hull(black,[(-60,28,114,x),(-47,29,127,x)],.39,12)
    hull(soot,[(-48,214,129),(-27,217,136),(-15,212,134)],.5,24)
    hull(steel,[(-28,218,136),(-20,218,135)],.5,24)
    hull(dark,[(-23,207,129),(-1,199,126),(47,142,107,-13),(70,86,92,-14)],.58)
    hull(iron,[(-23,78,122,134),(16,76,121,133),(38,70,111,127),(56,51,98,110)],.59)
    hull(iron,[(-24,65,121,-143),(13,60,117,-141),(47,43,92,-129)],.6)
    for i in range(2):
        x=63-i*48
        hull(iron,[(-14,28,125,x),(30+i*13,28,112,x),(66+i*13,24,90,x-15)],.54)
        fastener((x,119*s,12),(0,s,0),6)
    for y in [-68,0,68]:
        fastener((208-abs(y)*.045,y,0),(1,y*.004,0),5)

# Packed tile of mill scale, iron oxide, vertical runoff and fine diagonal gouges.
# BaronBody applies the Blender multiply tint after the GLB import.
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
base=np.clip(.423+coarse*1.08+fine*.71+runoff*.91,.165,.79)
rgb=np.stack([base*1.03,base,base*.943],axis=-1)
rust=np.clip((grain(54,19)*.36+grain(195,153)*.26-coarse-fine-.55)*1.8,0,.92)
rgb=rgb*(1-rust[:,:,None])+rust[:,:,None]*[.35,.17,.073]
rgb[base<.23]*=.42
for i in range(2450):
    x,y=rng.integers(0,n,2)
    a=rng.uniform(-.95,.95)+(pi/2 if i%3==0 else 0)
    t=np.arange(int(4+rng.exponential(24)))
    xx=(x+t*cos(a)).astype(int)%n
    yy=(y+t*sin(a)).astype(int)%n
    rgb[(yy-1)%n,xx]*=.54
    rgb[yy,xx]=rng.uniform(.57,.98)*np.array([1.,.96,.89])
pixels=np.ones((n,n,4),dtype='float32')
pixels[:,:,:3]=rgb
image=bpy.data.images.new('Patina',width=n,height=n)
image.pixels.foreach_set(pixels.clip(0,1).ravel())
image.update()
image.pack()

palette={iron:((.125,.112,.100),.54,.46),rim:((.165,.151,.137),.63,.37),
         steel:((.089,.08,.075),.6,.38),silver:((.39,.37,.325),.68,.32),
         bronze:((.108,.051,.023),.48,.57),dark:((.056,.049,.043),.59,.41),
         soot:((.032,.03,.029),.4,.51),black:((.012,.011,.01),.19,.63),
         lens:((1,.213,.019),0,.2),iris:((1,.86,.54),0,.2)}
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name==iron:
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
objects=bake(materials,locations,[iron,steel],.00145,1)
# Roll the grain around each cylinder, unwrapping faces that cross the back seam.
for obj in objects:
    part,mat,*_=obj.name.split('_')
    if mat!=iron or part.startswith(('Fist','Foot','Pelvis')):
        continue
    mesh=obj.data
    uv=mesh.uv_layers.active.data
    repeat=3 if part=='Torso' else 1
    cy=(.052 if part.endswith('L') else -.052) if part.startswith('Arm') else 0
    for face in mesh.polygons:
        if abs(face.normal.z)>.76:
            continue
        mid=atan2(face.center.y-cy,face.center.x)
        for i in face.loop_indices:
            x,y,z=mesh.vertices[mesh.loops[i].vertex_index].co
            a=atan2(y-cy,x)
            u=(a/(2*pi)+round((mid-a)/(2*pi)))*repeat
            uv[i].uv=(u+.23*(part.endswith('L')),z*1.6+locations[part][2]*.0017)
bpy.ops.export_scene.gltf(filepath=str(out.parent/'baron'/'baron.glb'),export_format='GLB')
pose.update(json.loads((out/'baron-rest.json').read_text()))
pose_links(objects)
studio('baron.blend')
