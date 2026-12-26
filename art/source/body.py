"""Rebuild Riveter 001 in Blender 4.3: blender -b -t 2 -P art/source/body.py.
Link-local dimensions in mm. +X faces the opponent, +Z is up, -Y is the right hand.
Left-handed geometry has its own winding and shares the same materials.
"""
from pathlib import Path
from math import sin, cos, pi, radians
from collections import defaultdict
import json
from mathutils import Matrix
import bpy
import bmesh
import numpy as np
from mathutils import Vector as V

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parent
pieces = defaultdict(lambda: ([], []))
steel, dark, black, silver, bronze, pale = 'Plate','Gunmetal','Rubber','Chrome','Oxide','Patch'

def mesh(mat, vertices, faces):
    verts, polys = pieces[link, mat]
    base = len(verts)
    verts.extend(tuple(V(p)*.001) for p in vertices)
    polys.extend(tuple(base+i for i in f) for f in faces)

def skin(mat, rings, closed=True, caps=True):
    n = len(rings[0])
    faces = []
    for row in range(len(rings)-1):
        for i in range(n if closed else n-1):
            a, b = n*row+i, n*row+(i+1)%n
            faces.append((a,b,b+n,a+n))
    if caps:
        k = n*(len(rings)-1)
        faces.extend([tuple(reversed(range(n))),tuple(range(k,k+n))])
    mesh(mat, [p for ring in rings for p in ring], faces)

def axis(a,b):
    w = (V(b)-V(a)).normalized()
    u = w.orthogonal().normalized()
    return w,u,w.cross(u)

def turned(mat, a, b, profile, n=16):
    w,u,v = axis(a,b)
    rays = [u*cos(i*2*pi/n)+v*sin(i*2*pi/n) for i in range(n)]
    skin(mat, [[V(a).lerp(V(b),t)+ray*r for ray in rays] for t,r in profile])

def tube(mat,a,b,r,n=16,lip=.09):
    turned(mat,a,b,[(0,r*.91),(lip,r),(1-lip,r),(1,r*.91)],n)

def stud(p, normal, r=5, slotted=False):
    p, w = V(p), V(normal).normalized()
    turned(bronze,p-w*2,p+w*1.1,[(0,1.45*r),(1,r*1.18)],10)
    turned(dark,p,p+w*2.1,[(0,r*1.14),(1,r)],10)
    if slotted:
        turned(silver,p+w,p+w*(r*.55),[(0,r),(.8,r),(1,r*.8)],6)
    else:
        turned(silver,p+w,p+w*(r*.85+1),[(0,r),(.45,r*.92),(.83,r*.65),(1,r*.32)],10)

def ring(z,rx,ry,cx=0,cy=0,exp=1,n=24):
    def f(t):
        return np.sign(t)*abs(t)**exp
    return [(cx+rx*f(cos(i*pi*2/n)),cy+ry*f(sin(i*pi*2/n)),z) for i in range(n)]

def hull(mat,rows,exp=.75,n=20):
    skin(mat,[ring(*row,exp=exp,n=n) for row in rows])

def panel(mat,sections,thickness=6,n=14,pins=(),bow=0):
    # Offset open cylindrical sections form overlapping rolled armour.
    def at(row,t,d):
        z,rx,ry,a,b,*offset = row
        x,y = (offset+[0,0])[:2]
        theta = radians(a+(b-a)*t)
        normal = V((cos(theta),sin(theta),0))
        point = V((x+rx*cos(theta),y+ry*sin(theta),z+bow*sin(pi*t)))
        return point+normal*d,normal
    rows = []
    for row in sections:
        rows.append([at(row,i/n,0)[0] for i in range(n+1)]+
                    [at(row,i/n,-thickness)[0] for i in range(n,-1,-1)])
    # Close curved ends with quads rather than concave n-gons.
    skin(mat,rows,caps=False)
    for row in [rows[0],rows[-1]]:
        mesh(mat,row,[(i,i+1,2*n-i,2*n+1-i) for i in range(n)])
    for index,t,r in pins:
        p,w=at(sections[index],t,0)
        stud(p,w,r)

def jack(a,b,r):
    a,b=V(a),V(b)
    def p(t): return a.lerp(b,t)
    tube(silver,a,b,r*.64)
    tube(dark,p(.02),p(.56),r)
    tube(steel,p(.08),p(.47),r*1.02)
    for t in [.04,.48,.86]:
        tube(bronze,p(t),p(t+.05),r*1.08)
    tube(dark,p(.91),b,r)

def hinge(x,z,y,r,depth,side=-1):
    def p(d): return (x,y+d*side,z)
    tube(black,p(-depth),p(depth),r,24)
    for a,b,scale,mat in [(.72,.89,1.04,dark),(.88,.96,.96,bronze),
                          (.95,1,.85,steel),(1,1.025,.69,black),(1.02,1.065,.6,silver)]:
        tube(mat,p(depth*a),p(depth*b),r*scale,24)
    tube(dark,p(depth*1.05),p(depth*1.09),r*.27,8)
    if r>50:
        tube(bronze,p(-depth),p(-depth*1.04),r*.83,24)
        tube(dark,p(-depth*1.04),p(-depth*1.07),r*.77,24)
        tube(silver,p(-depth*1.07),p(-depth*1.1),r*.52,18)
        tube(black,p(-depth*1.1),p(-depth*1.13),r*.3,8)
        for i in range(6):
            a=pi*i/3
            stud((x+r*.75*cos(a),p(1.002*depth)[1],z+r*.75*sin(a)),(0,side,0),3.5,True)

def conduit(points,r):
    for a,b in zip(points,points[1:]):
        tube(black,a,b,r,10)
        for t in [.15,.45,.75]:
            tube(dark,V(a).lerp(V(b),t),V(a).lerp(V(b),t+.075),r*1.05,10)

link='Torso'
# Spine, shoulder carrier, short bellows under the welding helmet.
tube(black,(0,0,-315),(0,0,295),74,24)
for i in range(6):
    z=-303+i*39
    tube(dark,(-12,0,z),(-12,0,z+26),90,10)
    tube(steel,(0,0,z+4),(0,0,z+19),90,10)
tube(dark,(0,-312,180),(0,312,180),68,24)
hull(dark,[(-98,113,160),(-54,126,185),(122,142,224),(201,110,184),(237,98,126)])
for z in [245,266,287,308,329]:
    tube(silver if z==287 else dark,(16,0,z),(16,0,z+14),83,24)
for s in [-1,1]:
    for j in [0,1]:
        start=(106-j*55,s*(73+29*j),-334)
        end=(88-j*53,s*(141+19*j),-20)
        jack(start,end,21)
        tube(dark,(end[0],end[1],-90),end,29)
        hinge(start[0],start[2],start[1],28,21,s)
    tube(dark,(0,202*s,180),(0,283*s,180),82,20)
    for y in [222,246,267]:
        tube(silver,(0,y*s,180),(0,(y+8)*s,180),80,20)
    jack((-122,64*s,-119),(-99,185*s,138),19)
    conduit([(-57,91*s,-322),(-99,147*s,-168),(-86,123*s,18)],12)
    conduit([(32,71*s,319),(59,92*s,251),(75,160*s,190)],11)
    tube(dark,(0,82*s,232),(0,228*s,190),72,20)
    for k in range(5):
        d=93+k*19
        tube(steel,(0,d*s,240-(d-90)*.35),(0,(d+15)*s,235-(d-90)*.35),78,20)
    jack((64,87*s,175),(22,74*s,337),13)
    for k in range(3):
        y=(183+k*16)*s
        tube(black,(0,y,210),(0,y+11*s,207),79,18)
    tube(bronze,(0,175*s,207),(0,186*s,204),78,20)
# Three rib bands, split breastplate, dorsal cover and inspection hatch.
for j in range(3):
    z=-122+j*58
    panel(dark if j==0 else steel,[(z,123+j*8,167+j*14,-162,162),
        (z+24,137+j*9,183+j*15,-164,164),(z+82,139+j*10,198+j*14,-157,157)],
        11,32,[(1,.25,5),(1,.75,5)],-12)
panel(steel,[(-81,146,177,87,273),(33,157,212,80,280),(166,158,228,86,274),
    (213,143,199,97,263),(258,94,152,119,241)],10,22,[(1,.08,6),(1,.92,6),(3,.24,6),(3,.76,6)])
for s in [-1,1]:
    for i in range(5):
        z=20+i*25
        tube(black,(-155,32*s,z),(-136,111*s,z+16),10,10)
        tube(steel,(-157,32*s,z+6),(-137,111*s,z+22),8,10)
# Seam slopes from left collar towards the right hip.
panel(steel,[(-104,144,191,-75,-6),(-71,150,209,-83,-3),(8,168,231,-86,2),
             (99,178,244,-79,9),(174,158,233,-65,15),(220,119,196,-58,17),
             (248,92,151,-49,19)],10,16,[(1,.09,6),(2,.08,5),(4,.1,6),(5,.14,5)],21)
panel(steel,[(-94,141,191,-5,83),(-26,152,206,1,87),(68,167,228,8,90),
             (157,152,230,14,80),(223,124,201,20,61),(246,93,158,21,54)],11,14,
             [(1,.82,6),(1,.22,6),(3,.9,6)],16)
panel(steel,[(13,178,244,-79,2),(41,184,250,-83,5),(132,182,251,-74,12),
             (193,159,230,-61,17),(231,128,187,-49,19)],8,18,[(1,.07,6),(3,.08,6)],-29)
panel(bronze,[(11,178,244,-79,2),(16,180,246,-80,2)],6,18,bow=-29)
panel(dark,[(9,174,241,-79,2),(13,177,244,-79,2)],6,18,bow=-29)
for z,x,y in [(15,174,7),(48,181,17),(129,178,38),(190,150,49)]:
    tube(bronze,(x-8,y,z),(x+1,y+1,z+29),3,9)

panel(pale,[(38,176,238,11,45),(66,182,244,12,66),(148,168,241,17,68),
            (206,143,215,22,56)],7,12,
            [(0,.18,4),(0,.86,4),(1,.06,4),(1,.93,4),(2,.06,4),(2,.915,4),
             (3,.1,4),(3,.5,4),(3,.9,4)],-7)
for z,x,y in [(-77,154,-35),(-10,164,-17),(50,185,0),(111,186,20),(173,168,38),(217,142,37)]:
    stud((x-4,y,z),(1,y*.003,.0019*(z-88)),15)
for s in [-1,1]:
    panel(steel,[(201,111,178,31*s,144*s),(252,88,157,48*s,141*s),
                 (283,58,136,59*s,126*s)],9,10,[(1,.2,6)],8)
    for i in range(3):
        stud((-134,106*s,9+i*66),(-1,.52*s,0),6)
panel(dark,[(-119,135,174,-74,64),(-85,151,192,-78,75)],6,20,
      [(1,.11,5),(1,.9,5),(1,.72,5)],14)
for side in [-1,1]:
    jack((-78,57*side,-307),(-130,89*side,-56),17)
    tube(black,(-78,57*side,-295),(-55,52*side,-117),27)
link='Pelvis'
hull(dark,[(-101,84,91),(-46,109,145),(29,125,179),(79,101,140)])
panel(steel,[(15,144,215,73,287),(60,142,201,87,273),(85,125,175,90,270)],
      9,22,[(1,.22,6),(1,.43,6),(1,.57,6),(1,.78,6)])
for s in [-1,1]:
    panel(steel,[(-2,135,218,16*s,106*s),(37,158,227,20*s,108*s),
                 (84,140,188,28*s,106*s)],9,10,[(1,.12,6),(1,.72,6)],-11)
    tube(black,(103,60*s,-45),(48,138*s,-32),28)

for s in [-1,1]:
    hinge(0,0,137*s,73,55,s)
    jack((78,89*s,-18),(67,86*s,89),26)
    stud((121,66*s,55),(1,0,0),10)
panel(steel,[(-3,139,207,-178,178),(41,146,198,-178,178),(76,111,160,-178,178)],
      11,36,[(1,.31,7),(1,.69,7),(1,.88,7),(1,.12,7)],-38)
panel(steel,[(-118,95,115,-19,19),(-78,135,144,-20,20),(10,154,192,-20,20),
             (62,139,177,-26,26)],11,10,[(2,.1,6),(2,.9,6),(3,.1,5),(3,.9,5)])
link='Arm'
hinge(0,175,0,84,82)
tube(dark,(0,0,-177),(0,0,178),49)
jack((-47,-17,-138),(-53,-16,144),21)
panel(steel,[(-132,73,71,-140,34),(-76,83,80,-160,48),(36,83,84,-155,44),
     (106,64,68,-152,27)],7,16,[(1,.1,5),(1,.9,5),(2,.18,4)])
panel(dark,[(-86,87,83,-134,-55),(-59,89,85,-138,-54),(47,86,87,-124,-43),
            (77,78,79,-127,-52)],6,9,[(1,.1,4),(1,.9,4),(2,.9,4)])
tube(bronze,(0,0,-126),(0,0,-114),68,20)
hinge(0,-175,0,65,73)
# Shoulder bell and rolled lower lip.
hull(dark,[(111,100,103,0,-13),(145,110,113,0,-14),(204,106,108,0,-12),
           (238,84,89,0,-11),(258,45,57,0,-11)],.99)
panel(steel,[(90,106,119,-198,17,0,-10),(113,120,125,-201,21,0,-10),
             (169,125,130,-201,22,0,-9),(213,114,115,-202,24,0,-9),
             (251,83,90,-207,26,0,-7),(275,36,42,-212,31,0,-4),
             (276,12,18,-215,34,0,-4)],9,24,[(1,.06,5),(1,.93,5),(3,.15,4),(3,.87,4)],18)
panel(bronze,[(89,107,119,-197,17,0,-10),(97,114,123,-199,18,0,-10)],5,22,bow=18)
# Painted stencil bent over the bell. Only fitted on the right shoulder.
def digit(x,z):
    a=radians(-43+x*.46)
    rz=z+20
    radius=128-abs(min(0,rz-187))*.09-max(0,rz-187)*.25
    return (radius*cos(a),-10+(radius+5)*sin(a),rz)
for x0,x1,z0,z1 in [(-36,-27,126,179),(-12,-3,126,179),(-27,-12,126,135),
                    (-27,-12,170,179),(16,26,126,179),(7,16,165,175)]:
    for z in range(z0,z1,4):
        z2=min(z+4,z1)
        mesh('Stencil',[digit(x0,z),digit(x1,z),digit(x1,z2),digit(x0,z2)],[(0,1,2,3)])
panel(dark,[(80,114,118,-197,17,0,-10),(95,115,119,-198,17,0,-10)],7,22,bow=18)
link='Fore'
tube(dark,(0,0,-152),(0,0,198),45)
jack((-44,0,-133),(-55,0,154),20)
jack((40,-31,-122),(44,-29,123),14)
hull(steel,[(-122,56,59),(-95,63,66),(-28,76,73),(42,84,83),(105,77,74),(136,57,62)],.96)
panel(dark,[(-109,65,66,-149,-43),(-57,78,79,-152,-41),(65,90,90,-146,-31),
            (150,68,71,-136,-44)],7,12,[(1,.08,4),(1,.92,4),(2,.06,5),(2,.93,5)])
for z,r in [(-138,61),(-122,66),(114,68)]:
    tube(bronze if z==-122 else dark,(0,0,z),(0,0,z+11),r,24)
panel(steel,[(-92,68,71,-26,45),(-34,83,78,-22,49),(67,86,85,-15,47),
             (123,73,73,-12,39)],6,9,[(1,.1,5),(2,.1,5)])
link='Fist'
# Rigid closed hand. Wrist above, striking surface at Z = -83.5 mm.
def phalanx(mat,a,b,width,depth,across=(0,1,0)):
    w=(V(b)-V(a)).normalized()
    u=V(across).cross(w).normalized()
    v=w.cross(u)
    rings=[]
    for t,k in [(0,.72),(.13,.96),(.31,1),(.72,.97),(.89,.88),(1,.65)]:
        c=V(a).lerp(V(b),t)
        rings.append([c+(u*x*depth+v*y*width)*k for x,y in
                      [(1,.58),(.64,1),(-.64,1),(-1,.58),
                       (-1,-.58),(-.64,-1),(.64,-1),(1,-.58)]])
    skin(mat,rings)

def pin(x,y,z,r,half):
    # Recessed axle, brass washer and hexagonal keeper.
    tube(black,(x,y-half,z),(x,y+half,z),r,14)
    tube(steel,(x,y-half+3,z),(x,y+half-3,z),r+1.6,14,.15)
    for sign in (-1,1):
        def p(d): return (x,y+sign*(half+d),z)
        tube(bronze,p(-1),p(.8),r*.8,14)
        tube(silver,p(.75),p(1.7),r*.62,12)
        tube(dark,p(1.6),p(2.4),r*.31,6)

hull(black,[(-45,40,59),(-17,49,67),(28,52,66),(62,41,46)],.55)
for z,r,mat in [(47,51,dark),(55,54,steel),(63,52,black),(71,50,dark)]:
    tube(mat,(0,0,z),(0,0,z+8),r,20)
panel(steel,[(-27,66,73,109,251),(4,72,76,103,257),(36,66,71,109,251),
             (59,52,56,112,248)],7,14,[(1,.07,5),(1,.93,5),(2,.22,4),(2,.78,4)])
# A stepped knuckle line, from little finger to index. Each digit closes
# around the palm with a distinct pivot at each change of direction.
for y,w,dz,x in [(-57,14,12,-43),(-21,16,4,-49),(17,17,0,-51),(54,16,3,-48)]:
    z=-60+dz
    pin(x,y,z,20,w)
    pin(13,y,z+1,17,w)
    pin(49,y,-29+dz,13,w)
    phalanx(dark,(x-7,y,z+1),(x-7,y,25),w,17)
    phalanx(steel,(x-12,y,z-4),(x-16,y,14),w-1,12)
    phalanx(pale,(x-4,y,z),(9,y,z+1),w,21.5)
    phalanx(steel,(22,y,z+4),(48,y,-30+dz),w,17)
    phalanx(dark,(49,y,-22+dz),(44,y,17),w-1,14)
    # Raised knuckle guards, leaving the hinge rims visible.
    phalanx(steel,(x-10,y,z+7),(x+6,y,z-13),w,14)
    stud((x-27,y,z+18),(-1,0,0),3.2)
    stud((x-27,y,1),(-1,0,0),3)
    stud((45,y,z+8),(.65,0,-.76),3.4)
    tube(dark,(-68,y,14),(-56,y*.73,41),6,10)
# Opposed thumb crosses the curled fingers. Its base nests in the cuff.
pin(12,56,31,20,19)
phalanx(steel,(9,58,36),(51,56,7),20,20)
pin(49,50,8,18,19)
phalanx(black,(54,55,9),(62,-26,-9),17,15,(0,0,1))
phalanx(steel,(55,57,9),(62,13,-1),20,18,(0,0,1))
tube(bronze,(61,16,0),(61,10,-1),16,16)
phalanx(pale,(62,9,-2),(55,-35,-10),17,17,(0,0,1))
stud((77,32,5),(1,0,0),4)
stud((75,-11,-6),(1,0,0),3)
# Lower cuff and the elbow's service plate.
link='Fore'
panel(dark,[(-121,65,66,-179,50),(-109,69,70,-178,50)],6,20)
for a in [-136,-100,-57,-16]:
    u=(cos(radians(a)),sin(radians(a)),0)
    stud((u[0]*69,u[1]*70,-114),u,4)
panel(steel,[(90,88,89,-157,51),(119,79,79,-151,54),(154,71,77,-133,41)],7,14,
      [(1,.1,5),(1,.9,5),(1,.46,4)])
link='Thigh'
hinge(0,219,0,84,76)
tube(dark,(0,0,104),(0,0,216),72,20)
for z in [111,135,159,183]:
    tube(bronze if z==135 else black,(0,0,z),(0,0,z+12),83,20)
panel(dark,[(-141,87,90,33,157),(-18,102,105,24,164),(77,101,104,35,163),
             (128,95,96,46,141)],9,13,[(1,.15,5),(1,.85,5),(2,.85,6)])
panel(steel,[(-114,95,95,115,239),(-46,104,106,108,240),(71,106,106,120,222),
             (120,92,96,135,216)],8,14,[(1,.18,4),(1,.84,4),(2,.8,4)])

tube(black,(0,0,-232),(0,0,232),58)
jack((-51,-33,-168),(-63,-34,172),25)
jack((-36,42,-154),(-40,44,154),21)
for z in [1,28,55,82,109,136]:
    tube(dark,(0,0,z),(0,0,z+16),74,16)
hull(dark,[(-175,61,68),(-121,81,82),(-36,92,91),(63,89,88),(146,78,79)],.9)
panel(steel,[(-186,79,73,-143,32),(-141,90,91,-155,55),(-44,104,104,-155,61),
      (54,106,106,-137,50),(125,95,91,-108,28),(173,73,77,-84,18)],8,20,
      [(1,.07,5),(1,.93,5),(2,.06,5),(2,.95,5),(4,.07,5),(4,.94,5)],15)
panel(dark,[(-128,94,96,-149,-93),(-87,102,104,-148,-90),(65,107,108,-130,-77),
      (135,96,92,-104,-65)],7,8,[(1,.16,6),(1,.83,6),(2,.16,5),(2,.83,5)])
hinge(0,-242,0,78,82)
panel(steel,[(-315,74,75,-43,43),(-278,94,82,-57,57),(-230,98,85,-55,55),
             (-181,75,73,-46,46)],10,8,[(1,.1,5),(1,.9,5)])
panel(dark,[(-186,81,75,-143,32),(-175,84,81,-146,35)],5,16,bow=15)
jack((40,-58,51),(31,-60,176),18)
panel(bronze,[(-136,92,94,-155,55),(-131,94,96,-155,55)],6,20,bow=15)
panel(dark,[(-152,89,93,-157,-110),(-38,109,108,-161,-102),(44,112,112,-139,-91),
             (130,98,98,-118,-93)],6,8,[(1,.84,5),(2,.83,5)])
panel(steel,[(-191,89,82,-93,-29),(-132,101,103,-101,-19),
             (-28,111,113,-110,1),(57,111,115,-99,17),
             (124,98,103,-84,6),(156,86,88,-62,-6)],7,12,
             [(1,.09,6),(1,.9,6),(2,.91,6),(3,.085,6),(4,.9,6),(4,.11,6)],-11)
panel(dark,[(-178,94,83,-97,-26),(-166,95,89,-99,-24)],5,10,bow=-11)
for z in [80,102,124]:
    tube(silver,(-42,-81,z),(-20,-88,z+1),6,8)
link='Shin'
tube(dark,(0,0,-246),(0,0,239),47)
jack((-48,0,-173),(-64,0,182),23)
hinge(0,-240,0,55,67)
hull(dark,[(-154,54,57),(-11,67,76),(89,73,82),(161,57,69)])
panel(steel,[(-143,63,66,-147,56),(-93,65,69,-149,71),(14,79,82,-151,67),
             (97,88,92,-148,65),(156,76,83,-137,57),(181,62,77,-111,41)],7,16,
      [(1,.07,5),(1,.92,5),(3,.07,6),(3,.93,5),(4,.18,4),(4,.84,4)],10)
panel(dark,[(-127,65,69,-144,-61),(-49,75,78,-142,-58),(62,88,93,-141,-49),
            (133,88,91,-139,-64)],6,10,[(1,.14,5),(1,.86,5),(2,.86,5)])
tube(bronze,(0,0,-174),(0,0,-160),63,20)
tube(steel,(0,0,-207),(0,0,-169),71,20)
stud((67,0,-187),(1,0,0),8)
panel(steel,[(-126,65,67,82,209),(-63,74,78,79,207),(56,83,90,69,219),
            (134,80,80,84,201)],6,13,[(1,.05,4),(1,.95,4),(2,.9,5)])
panel(bronze,[(-140,65,66,-146,53),(-133,66,68,-147,56)],4,20,bow=9)
panel(dark,[(-130,67,68,-40,41),(-77,72,76,-43,43),
      (52,90,92,-42,46),(99,89,94,-37,41)],6,10,[(1,.1,4),(1,.9,4),(2,.1,4),(2,.9,4)])
panel(steel,[(-129,70,72,-30,29),(-71,78,81,-42,33),
       (35,97,96,-45,37),(110,95,98,-42,36),(156,83,86,-31,30)],8,11,
       [(1,.08,4),(1,.9,4),(3,.1,5),(3,.92,5)],-12)
panel(bronze,[(-117,73,74,-32,29),(-110,74,75,-33,30)],4,10,bow=-12)
link='Foot'
for i in range(7):
    x=-151+50*i
    hull(black,[(-59,20,89,x),(-51,22,98,x),(-37,22,98,x)],.36,12)
hull(black,[(-48,181,101),(-42,188,112),(-24,187,110)],.46)
hull(bronze,[(-27,186,109),(-20,184,106)],.46)
hull(dark,[(-24,181,104),(-3,175,103),(21,142,92), (51,85,79,-15)],.54)
hull(steel,[(-20,68,102,115),(-4,68,103,115),(16,60,96,111),(35,46,87,99),
            (41,32,79,93)],.6)
hull(steel,[(-21,51,95,-126),(8,45,95,-125),(40,32,72,-108)],.55)
for i in range(2):
    x=39-52*i
    hull(steel,[(2,21,98,x),(31,22,90,x),(55,18,65,x)],.5,12)
    stud((x,-91,24),(0,-1,.3),6)

# Tileable weathering. Multi-scale mottling with short sanding cuts and oxidation.
rng=np.random.default_rng(23)
N=1024
def grain(n):
    field=rng.normal(size=(n,n))
    ix=np.arange(N)*n/N
    u=ix.astype(int)
    t=ix-u
    field=field[:,u]*(1-t)+field[:,(u+1)%n]*t
    return field[u,:]*(1-t[:,None])+field[(u+1)%n,:]*t[:,None]
noise=sum(grain(k)*amp for k,amp in [(8,.033),(32,.05),(96,.045),(256,.04),(1024,.076)])
rgb=np.ones((N,N,4),dtype='float32')
rgb[:,:,:3]=(.69+noise)[:,:,None]
rgb[noise<-.188,:3]*=[1,.52,.24]
for i in range(1550):
    x,y=rng.integers(0,N,2)
    a=rng.uniform(-.7,.7)+(pi/2 if i%4==0 else 0)
    t=np.arange(rng.integers(3,68))
    xx=(x+t*cos(a)).astype(int)%N
    yy=(y+t*sin(a)).astype(int)%N
    rgb[(yy+1)%N,xx,:3]*=.71
    rgb[yy,xx,:3]=[1,.97,.88]
image=bpy.data.images.new('Weathered',width=N,height=N)
image.pixels.foreach_set(rgb.clip(0,1).ravel())
image.update()
image.pack()
# Linear base colour, metalness and roughness.
palette={steel:((.44,.40,.37),.54,.46),dark:((.142,.126,.118),.57,.48),
         black:((.031,.028,.026),.27,.68),silver:((.56,.52,.48),.66,.35),
         bronze:((.42,.156,.044),.63,.43),pale:((.78,.66,.54),.45,.45),
         'Stencil':((.94,.83,.68),.12,.62)}
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name in [steel,dark,pale,'Stencil']:
        nodes=mat.node_tree.nodes
        tex=nodes.new('ShaderNodeTexImage')
        tex.image=image
        tex.location=(-720,240)
        mix=nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1
        mix.inputs[2].default_value=(*color,1)
        mix.location=(-340,250)
        mat.node_tree.links.new(tex.outputs[0],mix.inputs[1])
        mat.node_tree.links.new(mix.outputs[0],shader.inputs['Base Color'])
    materials[name]=mat

locations={'Torso':(0,0,1490),'Pelvis':(0,0,1100),'Arm':(0,-319,1495),
           'Fore':(0,-319,1122.5),'Fist':(0,-319,925),'Thigh':(0,-174,855),
           'Shin':(0,-174,365),'Foot':(0,-174,60)}
objects=[]
for (part,name),(verts,faces) in list(pieces.items()):
    x,y,z=locations[part]
    if y and name!='Stencil':
        locations[part+'L']=(x,-y,z)
        pieces[part+'L',name]=([(vx,-vy,vz) for vx,vy,vz in verts],
                              [tuple(reversed(f)) for f in faces])
for (part,name),(verts,faces) in pieces.items():
    key=part+'_'+name
    data=bpy.data.meshes.new(key)
    data.from_pydata(verts,[],faces)
    data.update()
    bm=bmesh.new()
    bm.from_mesh(data)
    if name!='Stencil':
        bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.000001)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(data)
    bm.free()
    ob=bpy.data.objects.new(key,data)
    bpy.context.collection.objects.link(ob)
    ob.location=V(locations[part])*.001
    ob.data.materials.append(materials[name])
    bpy.context.view_layer.objects.active=ob
    ob.select_set(True)
    if name in [steel,dark,pale]:
        mod=ob.modifiers.new('Rolled edges','BEVEL')
        mod.width=.0018
        mod.segments=2
        mod.limit_method='ANGLE'
        mod.angle_limit=.62
        mod.use_clamp_overlap=False
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # Continuous local projection, shared scale across articulated links.
    uv=data.uv_layers.new(name='Mill')
    for loop in data.loops:
        x,y,z=data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=((y+.55*x)*1.8,(z+.48*x-.21*y)*1.8)
    for poly in data.polygons:
        poly.use_smooth=True
    data.set_sharp_from_angle(angle=.68)
    mod=ob.modifiers.new('Machined normals','WEIGHTED_NORMAL')
    mod.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.select_set(False)
    objects.append(ob)
bpy.ops.export_scene.gltf(filepath=str(out.parent/'riveter'/'body.glb'),export_format='GLB')
bpy.ops.import_scene.gltf(filepath=str(out.parent/'riveter'/'riveter.glb'))
# Editable rigid links, in exactly the pose shown in the in-game studio.
pose=json.loads((out/'guard.json').read_text())
convert=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
def transform(key):
    return convert @ Matrix(pose[key]+[[0,0,0,1]]) @ convert.inverted()

bpy.data.objects['Riveter001'].matrix_world=transform('Head')
parents={}
for ob in objects:
    prefix=ob.name.split('_')[0]
    key=prefix if prefix in pose else prefix+'R'
    if key not in parents:
        parent=bpy.data.objects.new(key,None)
        bpy.context.collection.objects.link(parent)
        parent.matrix_world=transform(key)
        parent.empty_display_size=.04
        parents[key]=parent
    ob.parent=parents[key]
    ob.location=(0,0,0)
# Match the warm steel multiplier applied to the separate head in FighterShell.
mask=bpy.data.objects['Mask'].data.materials[0]
nodes=mask.node_tree.nodes
socket=nodes.get('Principled BSDF').inputs['Base Color']
if socket.links:
    texture=socket.links[0].from_socket
    tint=nodes.new('ShaderNodeMixRGB')
    tint.blend_type='MULTIPLY'
    tint.inputs[0].default_value=1
    tint.inputs[2].default_value=(.41,.36,.33,1)
    mask.node_tree.links.new(texture,tint.inputs[1])
    mask.node_tree.links.new(tint.outputs[0],socket)
eye=bpy.data.objects['Optics'].data.materials[0].node_tree.nodes.get('Principled BSDF')
eye.inputs['Emission Color'].default_value=(1,.28,.03,1)
eye.inputs['Emission Strength'].default_value=2.2
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.24,.21,.19)
scene.render.engine='CYCLES'
scene.cycles.samples=16
scene.cycles.use_denoising=False
scene.render.resolution_x=960
scene.render.resolution_y=1280
scene.render.resolution_percentage=100
bpy.ops.object.camera_add(location=(4.27,-1.81,1.35))
scene.camera=bpy.context.object
scene.camera.data.lens=72
scene.camera.rotation_euler=(V((0,0,1.035))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
for location,energy,radius,color in [((2,-3,4),380,2.4,(1,.86,.72)),
                                      ((1,3,2),220,2.2,(.79,.88,1)),
                                      ((-3,1,3),470,2.6,(1,.85,.66))]:
    bpy.ops.object.light_add(type='AREA',location=location)
    light=bpy.context.object
    light.data.energy=energy
    light.data.size=radius
    light.data.color=color
    light.rotation_euler=(V((0,0,1.2))-V(location)).to_track_quat('-Z','Y').to_euler()
bpy.ops.mesh.primitive_plane_add(size=200)
ground=bpy.context.object
ground.name='Studio floor'
surface=bpy.data.materials.new('Clay')
surface.diffuse_color=(.21,.17,.14,1)
ground.data.materials.append(surface)
bpy.ops.object.select_all(action='DESELECT')
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.overlay.show_overlays=False
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/'riveter-001.blend'),compress=True)
