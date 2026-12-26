"""Igla, League lightweight. Run blender -b -t 2 -P art/source/igla.py."""
from pathlib import Path
from math import sin, cos, pi
import sys
import json
import bpy
import numpy as np
from mathutils import Vector as V

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from forge import (begin, tube, stud, hull, turned, panel, phalanx, hinge, conduit,
                   jack, steel, dark, black, silver, bronze, bake, pose_links,
                   pose, studio, out, skin)

bpy.ops.wm.read_factory_settings(use_empty=True)
red,ink,gold,lens,iris,enamel='Crimson','Indigo','Gold','Lens','Iris','Ivory'
locations={'Head':(34,0,1879),'Torso':(0,0,1463),'Pelvis':(0,0,1100)}

def line(mat,pts,r=2):
    for a,b in zip(pts,pts[1:]):
        tube(mat,a,b,r,8)

def sheet(mat,rows,back=(-8,0,0)):
    # Folded solid sheet. Each row describes the visible cross section.
    v=V(back)
    skin(mat,[list(row)+[V(p)+v for p in reversed(row)] for row in rows],caps=False)
    from forge import mesh
    for row in (rows[0],rows[-1]):
        k=len(row)
        mesh(mat,list(row)+[V(p)+v for p in reversed(row)],
             [(i,i+1,2*k-i-2,2*k-i-1) for i in range(k-1)])

def radial_ring(mat,x,z,r,width,length,n=40):
    # Annulus with a real hole through the centre.
    def circle(dx,radius):
        return [(x+dx,radius*cos(a*2*pi/n),z+radius*sin(a*2*pi/n)) for a in range(n)]
    skin(mat,[circle(0,r),circle(length,r),circle(length,r-width),
              circle(0,r-width),circle(0,r)],caps=False)

def optic(x,z,r):
    def p(k): return (x+k*r,0,z)
    turned(dark,p(-.93),p(-.21),[(0,r*.91),(.44,r*1.14),(.84,r*1.14),(1,r)],16)
    tube(ink,p(-.24),p(-.05),r*.98,32)
    tube(black,p(-.07),p(0),r*.86,40)
    radial_ring(silver,x,z,r*.82,r*.049,2)
    radial_ring(lens,x,z,r*.72,r*.15,3)
    tube(steel,p(0),p(.05),r*.52,32)
    tube(lens,p(.04),p(.07),r*.434,32)
    tube(iris,p(.065),p(.087),r*.31,32)
    for i in range(8):
        t=(i+.5)*pi/4
        stud((x-r*.069,r*.92*sin(t),z+r*.92*cos(t)),(1,0,0),r*.043)

def heraldry(x,y,z,s=1,k=1,mat=gold):
    # Three tapered strokes of the needle device.
    for a in [-1,0,1]:
        t=y+a*10*k
        sheet(mat,[[(x,(t-1)*s,z-(20 if a==0 else 6)*k),(x,(t+1)*s,z-(20 if a==0 else 6)*k)],
                   [(x,(t-3*k)*s,z+11*k),(x,(t+3*k)*s,z+11*k)]],(-3,0,0))

begin('Head')
hull(black,[(-118,59,61,23),(-52,99,93,3),(37,105,104),(80,88,85)],.71,16)
# Projecting jaw, two cheek guards, and the optical rail between them.
hinge(0,-8,0,47,105,1)
for s in (-1,1):
    sheet(red,[[(105,25*s,-112),(69,68*s,-92),(9,96*s,-52)],
               [(112,51*s,-55),(85,93*s,-23),(3,109*s,1)],
               [(92,57*s,4),(73,93*s,26),(-8,108*s,36)],
               [(65,63*s,41),(46,94*s,53),(-18,92*s,54)]],(-15,-8*s,0))
    line(steel,[(108,45*s,-26),(80,97*s,5),(21,109*s,14)],5)
    line(black,[(106,47*s,-33),(81,97*s,-3),(21,110*s,7)],3)
    tube(steel,(-5,104*s,1),(-5,122*s,1),43,26)
    tube(ink,(-5,119*s,1),(-5,128*s,1),33,26)
    stud((-5,128*s,1),(0,s,0),9,True)
    sheet(red,[[(117,0,-133),(109,36*s,-127),(78,59*s,-106)],
               [(128,0,-108),(122,48*s,-102),(77,81*s,-79)],
               [(133,0,-69),(126,51*s,-64),(66,101*s,-32)]],(-15,0,0))
    line(steel,[(116,0,-134),(109,36*s,-129),(76,61*s,-107),(24,94*s,-72)],3)
    line(lens,[(43,93*s,-75),(69,83*s,-89)],2.3)
    stud((104,73*s,-72),(.65,s,0),3)
    for z in [-50,-41]:
        tube(dark,(110,28*s,z),(104,57*s,z+1),4,8)
optic(142,0,43)
# Indigo kabuto, layered neck protection, curved brow, folded wings.
hull(ink,[(47,123,128,-7),(73,124,123,-9),(99,108,113,-10),(126,80,87,-11),
          (141,42,45,-8),(145,14,16,-7)],.97,32)
for i in range(3):
    z=61-47*i
    panel(ink,[(z-43,150+i*12,147+i*10,66,294,-12),(z+6,126+i*13,130+i*10,61,299,-12)],9,24)
    panel(steel,[(z-44,152+i*12,150+i*10,66,294,-12),(z-39,152+i*12,150+i*10,66,294,-12)],6,24)
for s in (-1,1):
    sheet(ink,[[(158,0,51),(146,78*s,43),(88,128*s,24),(26,137*s,22)],
               [(125,0,77),(105,70*s,70),(70,111*s,56),(20,123*s,55)]],(0,0,-12))
    line(gold,[(158,0,51),(146,78*s,43),(88,128*s,24),(26,137*s,22)],3)
    sheet(ink,[[(47,113*s,17),(39,159*s,5),(-16,184*s,5)],
               [(31,111*s,77),(11,140*s,83),(-44,163*s,75)]],(-9,-7*s,0))
    line(gold,[(47,113*s,17),(39,159*s,5),(-16,184*s,5),(-44,163*s,75),
               (11,140*s,83),(31,111*s,77)],3)
    # Swept two-prong gilt crest. The inner hook is shorter than the outer tine.
    arcs=[(121,1,72,17),(123,44,87,16),(117,88,119,13),(107,114,155,10),
          (99,129,196,8),(94,134,221,9),(89,132,244,6),(83,137,264,1.3)]
    def blade(rows):
        skin(gold,[[(x-5,(y-w)*s,z),(x+3,(y-w)*s,z),(x+8,y*s,z+3),
                     (x+2,(y+w)*s,z),(x-6,(y+w)*s,z)] for x,y,z,w in rows])
    blade(arcs)
    blade([(99,130,202,5),(96,123,217,8),(94,110,228,7),(91,96,226,1)])
    line(bronze,[(125,21*s,78),(125,49*s,87),(118,90*s,118),(109,116*s,158)],1.9)
tube(gold,(107,0,92),(128,0,92),32,8)
tube(black,(128,0,92),(133,0,92),27,8)
tube(ink,(133,0,92),(137,0,92),19,8)
for i in range(8):
    a=pi*i/4
    tube(lens,(132,22*cos(a),92+22*sin(a)),(135,22*cos(a),92+22*sin(a)),2.2,8)

begin('Torso')
tube(black,(0,0,209),(31,0,349),67,24)
for i in range(5):
    z=249+i*18
    tube(steel,(i*4,0,z),(i*4+1,0,z+10),72,20)
tube(black,(0,-313,180),(0,313,180),72,24)
hull(dark,[(-178,100,121),(-70,126,150),(32,154,197),(166,155,213),
           (224,126,188),(262,94,105)],.67,16)
# The outer breast plates wrap the ribs, leaving a channel for the cyan core.
for s in (-1,1):
    tube(steel,(0,205*s,180),(0,255*s,180),89,24)
    tube(red,(0,222*s,180),(0,234*s,180),94,24)
    for i in (0,1):
        tube(ink,(0,(235+11*i)*s,180),(0,(241+11*i)*s,180),89-i*6,24)
    sheet(red,[[(178,28*s,-1),(162,95*s,14),(138,162*s,32),(74,218*s,74),(-18,217*s,67)],
               [(191,37*s,81),(183,106*s,81),(157,177*s,97),(94,218*s,118),(-20,223*s,116)],
               [(185,43*s,149),(178,106*s,160),(142,164*s,177),(99,204*s,187),(-28,223*s,195)],
               [(123,43*s,238),(120,97*s,246),(92,164*s,249),(60,186*s,241),(-45,206*s,230)]],(-24,-16*s,-4))
    sheet(red,[[(93,126*s,-160),(72,162*s,-131),(21,172*s,-92),(-83,163*s,-66)],
               [(143,95*s,-58),(126,171*s,-29),(49,209*s,5),(-85,201*s,32)],
               [(161,95*s,6),(138,162*s,24),(74,218*s,66),(-56,215*s,58)]],(-21,-17*s,1))
    line(silver,[(161,95*s,11),(138,162*s,28),(74,218*s,70),(-38,217*s,62)],2)
    line(lens,[(131,171*s,33),(92,205*s,59)],1.8)
    sheet(red,[[(132,65*s,224),(133,130*s,220),(84,196*s,223)],
               [(82,77*s,266),(70,143*s,268),(6,196*s,245)]],(-19,0,-7))
    jack((26,97*s,-339),(59,155*s,-77),21)
    conduit([(-57,93*s,-311),(-103,128*s,-135),(-117,153*s,111)],13)
    for z in [-221,-174,-127]:
        tube(silver,(45,113*s,z),(53,123*s,z+9),17)
    phalanx(ink,(-104,58*s,-35),(-134,119*s,224),52,44)
    line(gold,[(-156,99*s,73),(-174,135*s,208)],3)
# A threaded lens carrier with a black pendant and a red central boss below.
phalanx(ink,(166,0,29),(161,0,204),65,40)
optic(237,142,72)
for z in [36,47,58]:
    tube(steel,(203,-25,z),(203,25,z),4,10)
for i in range(6):
    z=-332+44*i
    r=94+i*5
    hull(black,[(z-3,r,r+9),(z+46,r+8,r+16)],.59,12)
    hull(steel,[(z,r+3,r+15),(z+8,r+11,r+22),(z+40,r+10,r+18)],.65,10)
    line(dark,[(r+12,-52,z+9),(r+13,0,z+1),(r+12,52,z+9)],5)
tube(ink,(114,0,-49),(154,0,-49),60,10)
tube(silver,(152,0,-49),(159,0,-49),40,12)
tube(red,(158,0,-49),(168,0,-49),31,10)
stud((168,0,-49),(1,0,0),9,True)
for i in range(5):
    z=20+i*33
    panel(steel,[(z,165,180,158,202),(z+19,178,180,158,202)],12,12)
    panel(black,[(z+17,179,180,158,202),(z+24,174,180,158,202)],8,12)

begin('Pelvis')
hull(black,[(-112,59,84),(-44,103,127),(44,104,151),(78,89,116)],.69,16)
tube(dark,(0,-183,0),(0,183,0),73,24)
for s in [-1,1]:
    sheet(red,[[(115,0,-116),(108,39*s,-97),(69,88*s,-55)],
               [(127,0,18),(112,69*s,21),(74,113*s,45)]],(-22,-7*s,0))
    for k in range(2):
        dz=27*k
        line(red if k else steel,[(104,0,7+dz),(102,86*s,19+dz),(56,163*s,73+dz),
                                  (-39,179*s,74+dz),(-91,116*s,48+dz)],15)
    line(gold,[(122,0,33),(114,78*s,42),(57,161*s,98)],3)
    tube(ink,(0,106*s,4),(0,141*s,4),82,22)

def lames(s,count,top,y0,w,step,overhang,tilt):
    # Overlapping angular plates with continuous gold edge binding.
    for i in range(count):
        z=top-i*step
        y=y0+tilt*i
        a=w-i*3
        def row(d):
            v=y+d*tilt/step
            return [(a*.93,(v-38)*s,z-d-19),(a*.69,v*s,z-d),
                    (-a*.63,v*s,z-d),(-a*.96,(v-43)*s,z-d-17)]
        outer=row(step+overhang)
        sheet(ink,[row(0),outer],(0,-10*s,-4))
        line(gold,outer,4 if w>90 else 2.7)
        for j in (0,3):
            line(gold,[row(0)[j],outer[j]],3.7 if w>90 else 2.6)
        for j in (1,2):
            stud(V(outer[j])+V((0,0,9)),(0,s,.34),3)

for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',295,1455),('Fore',295,1082.5),('Fist',295,885),
                     ('Thigh',174,855),('Shin',174,365),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    hinge(0,175,0,80,71,s)
    hull(black,[(-172,37,42),(-72,49,53),(71,66,57),(174,79,71)],.71,16)
    hull(red,[(-50,49,52),(-35,62,64),(35,73,71),(95,66,68)],.57,12)
    hull(steel,[(-73,50,53),(-50,57,58)],.64,12)
    heraldry(74,0,26,s,.68)
    lames(s,4,284,43,122,57,13,28)
    for x in [-1,1]:
        jack((31*x,28*s,-165),(47*x,38*s,-56),14)
    hinge(0,-175,0,50,52,s)
    begin('Fore'+side)
    hull(steel,[(-161,34,34),(-71,51,46),(83,57,54),(154,44,45)],.64,14)
    for d in (-1,1):
        jack((40*d,4*s,-145),(54*d,9*s,137),11)
    for z,r in [(-142,43),(-119,46),(75,63),(132,56)]:
        tube(red if z==-142 else dark,(0,0,z),(0,0,z+12),r,16)
    lames(s,3,118,76,67,73,9,-3)
    panel(ink,[(-111,49,52,-41,41),(58,67,59,-39,39)],8,6)
    line(lens,[(52,0,-83),(64,0,22)],1.7)
    begin('Fist'+side)
    hull(black,[(-50,41,62,-7),(-10,52,66,-5),(37,40,59),(68,36,41)],.59)
    tube(ink,(0,0,43),(0,0,72),44,20)
    panel(red,[(-26,65,75,105,255),(11,72,76,106,254),(51,53,56,123,237)],10,16)
    for i in range(4):
        y=s*(i-1.5)*36
        z=-55.75+(5 if i==3 else 0)
        digit=red+'_Finger'+str(i)
        phalanx(digit,(-50,y,z),(11,y,z),16.7,21)
        phalanx(digit,(15,y,z+1),(56,y,z+6),16.7,17)
        phalanx(digit,(58,y,z+8),(58,y,-15),16.7,16.5)
        phalanx(digit,(-51,y,z+6),(-54,y,-6),16.7,16)
        for x in [12,-46]:
            tube(black,(x,y-17.5,z+2),(x,y+17.5,z+2),16)
            tube(steel,(x,y-17.8,z+2),(x,y+17.8,z+2),11)
        if i in (0,3):
            edge=s*(-1 if i==0 else 1)
            tube(gold,(-46,y+17*edge,z+2),(-46,74.5*edge,z+2),10,16)
        tube(steel,(-68,y,z+11),(-73,y,z+11),7,12)
        tube(lens,(-72,y,z+11),(-74,y,z+11),4,12)
    thumb=red+'_Thumb'
    phalanx(thumb,(15,-s*49,38),(51,-s*47,22),17,16)
    phalanx(thumb,(54,-s*46,18),(58,-s*12,18),16,15,(0,0,1))
    phalanx(thumb,(56,-s*7,16),(49,s*26,13),14,15,(0,0,1))
    tube(ink,(55,-s*14,16),(55,-s*4,16),13)
    stud((72,-s*28,18),(1,0,0),2.5)
    begin('Thigh'+side)
    hinge(0,245,0,67,61,s)
    hull(ink,[(-207,44,45),(-57,59,56),(113,76,72),(219,60,65)],.62,14)
    hull(red,[(-103,60,56),(-24,74,72),(112,88,78),(158,76,75)],.64,12)
    sheet(red,[[(74,-42*s,-61),(87,12*s,-104),(38,67*s,-91)],
               [(93,-49*s,94),(106,14*s,146),(40,82*s,113)]],(-25,0,-3))
    heraldry(106,14,74,s,1.32,enamel)
    panel(red,[(-78,72,82,90*s-25,90*s+25),(155,75,94,90*s-28,90*s+28)],13,6)
    jack((-52,-26*s,-176),(-74,-37*s,172),14)
    for z in [-159,-136,-118]:
        tube(steel,(0,0,z),(0,0,z+10),56,14)
    hinge(0,-245,0,65,64,s)
    sheet(ink,[[(63,-29,-315),(90,0,-340),(63,29,-315)],
               [(72,-56,-228),(99,0,-235),(72,56,-228)],
               [(62,-45,-198),(87,0,-163),(62,45,-198)]],(-23,0,0))
    line(gold,[(62,-45,-198),(87,0,-163),(62,45,-198)],3)
    line(lens,[(87,-23,-219),(103,0,-228),(87,23,-219)],2)
    begin('Shin'+side)
    hull(steel,[(-227,39,39),(-68,48,44),(125,58,56),(220,52,48)],.66,16)
    hull(ink,[(-146,48,45),(-34,65,59),(98,73,63),(157,63,59)],.62,12)
    sheet(red,[[(36,-33,-179),(64,0,-209),(36,33,-179)],
               [(59,-48,-8),(85,0,-27),(59,48,-8)],
               [(68,-50,134),(88,0,105),(68,50,134)]],(-27,0,0))
    line(gold,[(68,-50,134),(88,0,105),(68,50,134)],3)
    for i in range(3):
        z=42-i*39
        panel(ink,[(z,78,70,s*92-33,s*92+33),(z+35,80,73,s*92-34,s*92+34)],10,6)
        panel(gold,[(z,80,71,s*92-33,s*92+33),(z+4,81,72,s*92-34,s*92+34)],6,6)
    jack((-44,-25*s,-202),(-59,-39*s,182),12)
    hinge(0,-245,0,48,47,s)
    begin('Foot'+side)
    hull(black,[(-60,161,87,6),(-48,167,89,7),(-31,164,88,6)],.47,16)
    hull(ink,[(-39,164,89,7),(-19,164,87,7),(7,141,74,2),(39,88,63,-7)],.51,16)
    hull(red,[(-26,72,86,103),(-6,72,85,101),(16,47,74,89),(31,17,68,67)],.52,12)
    for z in (-32,-25):
        tube(steel,(117,-74,z),(117,74,z),4,10)
    sheet(ink,[[(73,-71,14),(85,0,27),(73,71,14)],[(27,-59,52),(41,0,68),(27,59,52)]],(0,0,-17))
    line(gold,[(74,-71,16),(85,0,29),(74,71,16)],2.7)

rng=np.random.default_rng(92311)
n=1024
def grain(w,h):
    grid=rng.normal(size=(h,w))
    def interp(data,res):
        t=np.arange(n)*res/n
        k=t.astype(int)
        f=t-k
        return data[:,k]*(1-f)+data[:,(k+1)%res]*f
    return interp(interp(grid,w).T,h).T


# Deep lacquer with scattered hairline abrasions. Use the same UV scale across links.
base=np.clip(.805+grain(17,21)*.027+grain(130,159)*.039+grain(n,n)*.039,.53,1.)
rgb=np.repeat(base[:,:,None],3,axis=2)
for i in range(2050):
    x,y=rng.integers(0,n,2)
    a=rng.uniform(-.95,.95)+(pi/2 if i%3==0 else 0)
    t=np.arange(int(4+rng.exponential(9)))
    xx=(x+t*cos(a)).astype(int)%n
    yy=(y+t*sin(a)).astype(int)%n
    rgb[(yy-1)%n,xx]*=.54
    rgb[yy,xx]=rng.uniform(.88,1.)*np.array([1.,.96,.89])
pixels=np.ones((n,n,4),dtype='float32')
pixels[:,:,:3]=rgb
image=bpy.data.images.new('Lacquer',width=n,height=n)
image.pixels.foreach_set(pixels.clip(0,1).ravel())
image.update()
image.pack()


palette={red:((.52,.019,.032),.44,.32),ink:((.041,.033,.074),.51,.35),
         gold:((.68,.37,.075),.78,.27),enamel:((.87,.82,.71),.32,.37),
         steel:((.103,.091,.119),.64,.34),silver:((.40,.41,.49),.68,.28),
         bronze:((.28,.116,.032),.64,.43),dark:((.031,.026,.046),.55,.36),
         black:((.010,.009,.014),.31,.53),lens:((.015,.82,.93),0,.2),iris:((.51,1.,1.),0,.2)}
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name in [red,ink]:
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
objects=bake(materials,locations,[red,ink,steel],.0012,1)

bpy.ops.export_scene.gltf(filepath=str(out.parent/'igla'/'igla.glb'),export_format='GLB')
pose.update(json.loads((out/'igla-rest.json').read_text()))
pose_links(objects)
# The GLB is in metres. Only the Godot fist socket is a scaled unit cube.
for side in ('L','R'):
    bpy.data.objects['Fist'+side].scale=(1,1,1)
bpy.data.objects['Torso'].scale=(1,1,.93)
studio('igla.blend')
