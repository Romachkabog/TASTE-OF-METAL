"""Grom, League heavyweight. Run blender -b -t 2 -P art/source/grom.py."""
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

alloy,edge,slate,lens,iris='Argent','Rim','Slate','Lens','Iris'
locations={'Head':(34,0,2141),'Torso':(0,0,1576),'Pelvis':(0,0,1085)}
sides=(-1,1)

def fold(mat,rows,dx=-10):
    # Half profiles run from the centre ridge outwards.
    def mirror(row):
        return [(x,-y,z) for x,y,z in reversed(row[1:])]+row
    sheet(mat,[mirror(row) for row in rows],(dx,0,0))

def badge(x,z,w,h,mat=slate):
    sheet(mat,[[(x-3,-w,z),(x+3,0,z-h),(x-3,w,z)],
               [(x-3,-w,z+h),(x+5,0,z+h*1.35),(x-3,w,z+h)]],(-11,0,0))

# Helmet: a low angular crown, split glacier slit and flared cheek guards.
begin('Head')
hull(black,[(-129,65,58),(-89,90,82),(-26,112,102),(58,109,106),(105,76,80)],.74)
hull(slate,[(-4,115,111),(54,99,97),(103,73,75),(119,36,39),(123,23,26)],.84)
hull(alloy,[(38,128,121,-4),(73,119,113,-7),(110,95,93,-10),
            (133,65,65,-10),(142,28,37,-11)],.87,24)
fold(alloy,[[(152,0,9),(139,55,17),(87,106,38),(-13,121,31)],
            [(140,0,37),(127,58,43),(83,96,60),(-13,116,53)],
            [(118,0,83),(110,46,82),(61,92,81),(-13,114,81)]],-14)
fold(slate,[[(150,0,-22),(137,58,-12),(78,108,13)],
            [(151,0,12),(140,56,20),(82,107,39)]],-39)
fold(alloy,[[(113,0,-143),(101,29,-136),(55,55,-98)],
            [(149,0,-57),(139,53,-53),(87,90,-32)],
            [(145,0,-12),(136,54,-7),(89,92,4)]],-27)
for s in sides:
    def strip(mat,pts,h,t=5):
        row=[(x,y*s,z) for x,y,z in pts]
        sheet(mat,[row,[(x,y,z+h) for x,y,z in row]],(-t,0,0))
    strip(lens,[(151,12,-7),(139,54,1),(102,88,16)],10)
    strip(iris,[(152,18,-5),(140,54,4),(116,76,14)],4)
    # Pinned temple blades sweep back on either side of the crown.
    sheet(alloy,[[(96,96*s,36),(17,119*s,21),(-88,97*s,32)],
                 [(85,95*s,56),(-6,109*s,88),(-100,112*s,114)],
                 [(37,71*s,102),(-14,81*s,132),(-115,96*s,172)]],(0,-16*s,-4))
    line(edge,[(97,97*s,37),(18,120*s,22),(-87,98*s,34)],3)
    sheet(alloy,[[(58,72*s,-109),(-34,106*s,-97),(-124,124*s,-114)],
                 [(100,91*s,-12),(-20,122*s,10),(-114,81*s,36)]],(0,-21*s,0))
    for j in range(3):
        strip(slate,[(145-6*j,21,-62-11*j),(131-6*j,49,-55-11*j)],5)
    for x,z,d,r in [(-9,-25,119,42),(-9,-25,125,32),(-9,-25,128,19)]:
        tube({119:dark,125:edge,128:slate}[d],(x,(d-9)*s,z),(x,d*s,z),r,16)
    tube(lens,(-9,128*s,-25),(-9,130*s,-25),9,12)
    conduit([(-57,106*s,-36),(-70,118*s,-74),(-108,106*s,-101)],7)
    line(edge,[(143,19*s,-54),(110,15*s,-126)],2.5)
badge(148,39,13,16,edge)
for s in sides:
    line(slate,[(119,0,83),(111,46*s,82),(62,92*s,81),(-13,114*s,81)],2.8)
    line(steel,[(128,0,73),(118,46*s,72),(68,95*s,72)],2.1)
    line(slate,[(146,10*s,-15),(137,54*s,-10),(89,92*s,3)],3)
    sheet(slate,[[(119,33*s,-103),(98,57*s,-90)],[(139,37*s,-72),(120,65*s,-58)]],(-7,0,0))
    stud((108,69*s,-60),(1,.7*s,0),4,True)
    # Back of the helmet flares over the neck bearings.
    panel(steel,[(-114,120,112,115*s,181*s),(-42,119,107,117*s,181*s),
                  (26,115,105,124*s,181*s)],12,9)


begin('Torso')
# Exposed drive, stacked waist vertebrae and side actuators.
hull(black,[(-337,97,103),(-238,123,128),(-102,126,150),(61,159,239),
            (198,151,248),(239,121,185)],.73)
tube(black,(0,0,219),(0,0,374),84,24)
hull(slate,[(227,143,168),(266,137,156),(301,107,116),(310,104,115)],.84)
for z,r in [(275,133),(292,119),(306,110)]:
    hull(steel,[(z,r,r+12),(z+6,r-3,r+10)],.86)
for s in sides:
    # Vented collar running into the shoulder pivots.
    sheet(alloy,[[(141,60*s,213),(99,163*s,222),(0,195*s,222),(-128,118*s,202)],
                 [(132,65*s,251),(79,160*s,274),(-9,181*s,291),(-121,99*s,264)]],(0,-25*s,-11))
    sheet(dark,[[(102,167*s,233),(63,182*s,239),(8,195*s,249)],
                [(83,163*s,261),(42,181*s,271),(1,187*s,277)]],(0,-13*s,-8))
    for j in range(3):
        line(steel,[(72-22*j,(180+6*j)*s,238+5*j),(58-22*j,(176+6*j)*s,268+5*j)],5)
    line(edge,[(134,65*s,252),(81,161*s,275),(-7,182*s,292)],2.8)
    for i in range(4):
        z=-141+74*i
        w=173+i*22
        sheet(steel,[[(43,w*s,z-25),(-10,(w+8)*s,z-39),(-106,(w-41)*s,z-12)],
                     [(60,(w+12)*s,z+47),(-12,(w+22)*s,z+31),(-114,(w-27)*s,z+62)]],(0,-29*s,0))
        stud((-78,(w-5)*s,z+16),(-.58,s,0),6,True)

for z in range(250,366,24):
    tube(steel,(0,0,z),(0,0,z+10),94,24)
hull(slate,[(207,136,148),(245,138,166),(262,124,150),(281,104,121)],.79)
for i in range(5):
    z=-281+44*i
    hull(steel,[(z-34,116,131),(z,130,140),(z+6,127,137)],.65,14)
    fold(slate,[[(132,0,z-48),(117,88,z-24)],[(146,0,z-6),(119,96,z+12)]])
    line(silver,[(118,-88,z-24),(133,0,z-48),(118,88,z-24)],2.6)
for s in sides:
    tube(black,(0,s*192,180),(0,s*310,180),97,24)
    tube(steel,(0,s*228,180),(0,s*266,180),112,24)
    jack((55,120*s,-268),(105,155*s,-21),26)
    tube(steel,(90,125*s,-43),(114,169*s,-39),35,16)
    jack((-73,110*s,-257),(-108,151*s,9),22)
    tube(slate,(-78,90*s,-249),(-78,136*s,-249),34)
    tube(silver,(-78,135*s,-249),(-78,142*s,-249),18,10)
    tube(slate,(-108,131*s,4),(-108,167*s,4),29)
    conduit([(72,s*148,-240),(45,s*179,-91),(80,s*211,80)],16)
    for i in range(3):
        z=-213+i*60
        panel(slate,[(z,145,156+i*20,42*s,149*s),(z+49,144,177+i*22,39*s,151*s)],
              13,12,bow=32)
    tube(dark,(0,s*92,203),(0,s*218,211),69,20)
    for i in range(4):
        tube(silver,(0,(140+i*18)*s,216),(0,(149+i*18)*s,217),63,20)

# Broad articulated-looking swept breastplate, gaps expose the graphite chassis.
for i in range(3):
    z=99-i*83
    x=[191,198,177][i]
    w=[246,240,209][i]
    def layer(dx,dz):
        return [(x+dx,0,z+dz),(x+dx-10,74,z+dz+16),
                (x+dx-39,w*.72,z+dz+55),(x+dx-115,w,z+dz+93)]
    row=layer(0,0)
    top=layer(-7,81)
    if i==0:
        top=[(159,0,229),(153,80,237),(104,169,264),(45,221,244)]
    fold(alloy,[row,layer(4,23),top],-29)
    fold(edge,[layer(1,1),layer(3,6)],-6)
    fold(slate,[layer(-11,-15),layer(-10,6)],-29)
    for s in sides:
        stud((x-39,w*.72*s,z+69),(1,.65*s,0),4,True)
for s in sides:
    sheet(slate,[[(104,187*s,196),(57,243*s,223),(-116,223*s,197)],
                 [(104,154*s,239),(46,205*s,277),(-118,190*s,240)]],(0,0,-27))
    for i in range(4):
        tube(black,(76-i*22,177*s,252+i*2),(60-i*22,212*s,258+i*2),8,8)
    sheet(slate,[[(195,98*s,135),(174,168*s,168),(151,185*s,194)],
                 [(195,96*s,149),(178,161*s,180),(146,193*s,213)]],(-30,0,0))
    line(lens,[(196,102*s,144),(176,162*s,173)],2.5)
    jack((-153,85*s,-101),(-154,131*s,143),26)
    for z,y in [(-104,85),(142,131)]:
        tube(steel,(-107,y*s,z),(-175,y*s,z),35,12)
        tube(dark,(-173,y*s,z),(-182,y*s,z),23,12)
        stud((-181,y*s,z),(-1,0,0),10,True)
# Vertical diamond crest, inset twin lightning marks.
badge(207,96,36,60)
badge(213,101,26,43,edge)
badge(219,105,23,37,dark)
sheet(lens,[[(222,-3,79),(223,2,79)],[(225,0,107),(225,11,107)],[(226,-11,109),(226,11,109)],
            [(225,-11,111),(225,0,111)],[(223,3,137),(223,6,137)]],(-6,0,0))
for i in range(5):
    z=-127+i*66
    w=118+min(i,3)*33
    fold(alloy,[[(-172,0,z-37),(-148,w*.65,z-16),(-84,w,z+19)],
                [(-178,0,z+25),(-149,w*.6,z+52),(-72,w,z+79)]],26)
    tube(slate,(-182,0,z-37),(-182,0,z+20),21,8)

begin('Pelvis')
hull(black,[(-91,79,158),(-47,109,194),(52,126,187),(114,109,140)],.65,16)
hull(slate,[(-11,137,198),(43,156,214),(83,134,188)],.74)
hull(alloy,[(42,157,217),(63,155,213),(74,147,207)],.74)
for s in sides:
    tube(dark,(0,81*s,0),(0,178*s,0),82,20)
    jack((-42,165*s,52),(74,140*s,88),21)
badge(170,72,48,31,edge)
badge(177,74,34,21,slate)
# One suspended stack per direction, lapped and tapered toward the knees.
for sign,group in [(1,'Front'),(-1,'Back')]:
    for i in range(8):
        z=37-i*52
        x=sign*(174+i*3.4)
        w=132-6*i
        def apron(d,h):
            return [(x+sign*(d+30),0,z+h-26),(x+sign*(d+18),w*.70,z+h-12),
                    (x+sign*d,w,z+h)]
        fold(slate+'_'+group,[apron(-4,-63),apron(-4,3)],-10*sign)
        fold(alloy+'_'+group,[apron(8,-55),apron(9,-45),apron(0,3)],-10*sign)
        fold(edge+'_'+group,[apron(10,-53),apron(10,-49)],-5*sign)

for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',386,1628),('Fore',386,1255),('Fist',386,1058),
                     ('Thigh',174,840),('Shin',174,350),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    hinge(0,175,0,108,93,s)
    hull(slate,[(93,116,117),(181,133,126),(251,105,103),(285,64,76)],.82)
    panel(alloy,[(107,123,119,-38*s,37*s),(181,145,133,-46*s,42*s),(230,132,126,-42*s,49*s),
                 (275,94,105,-47*s,53*s),(296,49,85,-50*s,64*s)],16,13,bow=-18)
    hull(slate,[(-144,71,77),(-58,97,96),(90,110,105),(184,94,88)],.8)
    panel(alloy,[(-81,103,103,-69,69),(-31,115,113,-79,79),(113,113,120,-91,91)],
          15,14,bow=-18)
    jack((-78,-44*s,-118),(-94,-47*s,138),19)
    for i in range(2):
        z=-72+44*i
        panel(steel,[(z,116,111,-66,66),(z+10,118,117,-66,66)],10,11,bow=-21)
    tube(steel,(-78,-62*s,-118),(-78,22*s,-118),26)
    tube(steel,(-96,-67*s,136),(-96,12*s,136),27)
    conduit([(-98,51*s,-92),(-124,51*s,-13),(-100,48*s,125)],13)
    # Seven arched shoulder lames. The rows overlap, with a folded return on each lip.
    for i in range(7):
        z=294-46*i
        w=134+i*6 if i<4 else 151-(i-4)*6
        y=97+24*i-2.1*i*i
        def arch(d,h):
            return [(w*k,(y+r+d)*s,z+h-drop)
                    for k,r,drop in [(1,-95,34),(.89,-38,15),(.56,-7,4),
                                     (0,0,0),(-.58,-7,4),(-.9,-38,15),(-1,-95,34)]]
        sheet(alloy,[arch(27,-47),arch(29,-33),arch(0,9)],(-2,-18*s,-11))
        sheet(slate,[arch(22,-55),arch(20,-41)],(0,-18*s,-4))
        sheet(edge,[arch(28,-46),arch(29,-41)],(0,-6*s,0))
        for d in sides:
            a=(d*(w-2),s*(y-65),z-63)
            tube(slate,(a[0]-d*13,a[1],a[2]),a,14,6)
            stud(a,(d,0,0),6,True)
    sheet(alloy,[[(105,-47*s,225),(112,24*s,263),(96,78*s,284)],
                 [(0,-90*s,258),(0,14*s,314),(0,88*s,290)],
                 [(-112,-47*s,228),(-114,24*s,262),(-94,80*s,285)]],(0,0,-34))
    hinge(0,-175,0,79,91,s)
    begin('Fore'+side)
    tube(black,(0,0,-165),(0,0,195),63,20)
    for z in [111,134,-133,-109]:
        tube(steel,(0,0,z),(0,0,z+16),79)
    hull(slate,[(-121,74,75),(-94,78,78),(43,102,90),(104,77,82)],.72)
    hull(alloy,[(-104,87,87),(-53,106,99),(48,123,111),(94,113,103),(134,88,84)],.82,18)
    hull(steel,[(-123,85,84),(-101,91,91),(-87,99,97)],.82)
    hull(edge,[(-110,92,92),(-104,94,93)],.82)
    for d in sides:
        jack((-60,d*48,-102),(-84,d*52,104),13)
    fold(alloy,[[(-82,0,-130),(-69,54,-109)],[(-137,0,37),(-95,78,79)],
                [(-128,0,148),(-95,65,112)]],28)
    line(edge,[(-84,0,-122),(-139,0,38),(-130,0,141)],4)
    for i in range(3):
        panel(slate,[(-76+i*34,112+5*i,103+5*i,-40,40),
                     (-67+i*34,114+5*i,105+5*i,-40,40)],8,9,bow=-18)
    begin('Fist'+side)
    # 203 mm collision cube. Each fingertip returns towards the palm.
    hull(black,[(-65,58,87,-10),(-27,66,92,-8),(45,60,78),(83,52,60)],.54)
    tube(slate,(0,0,49),(0,0,91),67)
    tube(edge,(0,0,76),(0,0,87),70)
    panel(alloy,[(-37,88,101,99,261),(4,95,101,96,264),
                 (36,90,94,107,253),(70,68,72,131,229)],14,18)
    for i in range(4):
        y=s*(i-1.5)*49
        z=-74.5+(5 if i==3 else 0)
        digit=alloy+'_Finger'+str(i)
        phalanx(digit,(-65,y,z),(14,y,z),23,27)
        phalanx(digit,(19,y,z+1),(76,y,z+6),22,23)
        phalanx(digit,(77,y,z+8),(77,y,-19),22,22)
        phalanx(digit,(-70,y,z+3),(-74,y,-6),22,21)
        phalanx(slate,(71,y,-32),(60,y,-1),18,15)
        for x,r in [(16,21),(-65,22)]:
            tube(black,(x,y-24,z+3),(x,y+24,z+3),r,16)
            tube(steel,(x,y-24.4,z+3),(x,y+24.4,z+3),r*.63,12)
        tube(dark,(-91,y,z+21),(-97,y,z+21),10,10)
        tube(lens,(-96,y,z+21),(-98,y,z+21),5,10)
        line(slate,[(-92,y,-18),(-97,y,0),(-91,y,24)],4)
    thumb=alloy+'_Thumb'
    tube(dark,(38,-43*s,30),(38,-89*s,30),24)
    tube(edge,(38,-88*s,30),(38,-93*s,30),15)
    phalanx(thumb,(20,-s*66,50),(68,-s*64,28),24,23)
    phalanx(thumb,(73,-s*61,24),(78,-s*16,22),22,21,(0,0,1))
    phalanx(thumb,(76,-s*9,19),(64,s*35,16),19,19,(0,0,1))
    tube(black,(74,-s*19,21),(73,-s*5,21),18)
    stud((96,-s*35,22),(1,0,0),3)

    begin('Thigh'+side)
    hinge(0,245,0,87,75,s)
    hull(slate,[(-224,73,71),(-118,83,84),(83,94,86),(196,72,76)],.8)
    hull(alloy,[(-178,100,98),(-71,126,112,-6),(23,126,120,-6),
                (122,108,105,-4),(160,86,89,-4)],.86)
    panel(steel,[(-141,110,99,42*s,149*s),(-30,133,129,23*s,153*s),
                 (119,114,112,38*s,137*s)],10,14)
    panel(alloy,[(-93,130,126,56*s,119*s),(34,141,136,35*s,143*s),
                 (141,108,112,44*s,128*s),(173,96,92,55*s,122*s)],14,12,bow=12)
    for d,r,m in [(139,42,dark),(144,32,edge),(147,26,slate),(149,12,steel)]:
        tube(m,(0,(d-10)*s,37),(0,d*s,37),r,24)
    for i in range(3):
        z=-50+29*i
        panel(dark,[(z,141,132,48*s,66*s),(z+10,140,132,48*s,66*s)],9,5,bow=-3)
    # Raised upper cheek and ridged poleyn.
    panel(alloy,[(-115,119,114,-28,28),(-10,138,122,-42,42),(134,117,107,-30,30)],
          16,10,bow=-22)
    for d in sides:
        line(slate,[(94,d*55,-125),(102,d*81,-23),(99,d*53,121)],3)
        stud((127,d*33,-67),(1,d*.2,0),4,True)
    panel(slate,[(-148,113,102,-43,43),(-135,116,106,-43,43)],11,10,bow=-21)
    hinge(0,-245,0,90,99,s)
    fold(alloy,[[(97,0,-308),(74,55,-264)],[(119,0,-218),(88,82,-206)],
                [(93,0,-169),(81,73,-182)]],-42)
    badge(121,-229,29,25,slate)
    badge(127,-228,17,13,steel)
    line(edge,[(82,-72,-183),(94,0,-170),(82,72,-183)],3)
    begin('Shin'+side)
    tube(black,(0,0,-240),(0,0,234),68,20)
    hull(steel,[(-177,73,70),(-91,74,73),(98,84,84),(185,70,69)],.8)
    hull(alloy,[(-120,89,82,-8),(-34,122,114,-16),(72,129,114,-16),
                (131,110,97,-14),(165,92,85,-11)],.73,18)
    fold(alloy,[[(105,0,-179),(68,47,-128)],[(132,0,-13),(86,86,62)],
                [(111,0,167),(66,75,120)]],-31)
    for d in sides:
        line(slate,[(83,49*d,-126),(104,79*d,-19),(93,86*d,67),(68,76*d,120)],5)
        stud((86,73*d,-88),(1,.5*d,0),6,True)
    line(edge,[(106,0,-173),(133,0,-12),(112,0,164)],3)
    for d in sides:
        jack((53,64*d,-214),(68,73*d,-81),15)
        conduit([(-64,52*d,-215),(-76,59*d,-121),(-102,55*d,-44)],14)
    for i in range(3):
        panel(slate,[(-49+32*i,134,119,144,216,-16),
                     (-27+32*i,134,120,144,216,-16)],7,10,bow=-10)
    hinge(0,-245,0,69,90,s)
    begin('Foot'+side)
    hull(black,[(-60,198,116,7),(-45,206,125,6),(-28,207,124,5)],.51,20)
    hull(slate,[(-36,206,125,5),(-8,203,123,6),(26,157,110),(59,93,94)],.52,20)
    hull(alloy,[(-31,78,119,133),(-7,76,120,132),(21,69,111,125),(44,46,99,108)],.55)
    hull(alloy,[(-28,65,106,-132),(10,59,101,-131),(49,42,88,-112)],.62)
    for i in range(2):
        x=68-i*46
        hull(steel,[(-16,29,117,x),(41+i*12,32,104,x),(63+i*13,23,88,x-16)],.5)
        stud((x,112*s,16),(0,s,0),7,True)
    for d in sides:
        sheet(alloy,[[(132,d*110,-25),(-64,d*120,-29),(-148,d*108,-28)],
                     [(83,d*104,24),(-52,d*111,42),(-104,d*94,25)]],(0,-25*d,0))
        line(edge,[(131,d*111,-24),(-63,d*121,-28),(-148,d*109,-27)],3)
    for y in [-66,0,66]:
        x=180-abs(y)*.13
        phalanx(alloy,(x+35,y,-32),(x-2,y,27),27,14)
        line(slate,[(x+44,y,-31),(x+11,y,26)],3)

rng=np.random.default_rng(92312)
n=512
def grain(w,h):
    grid=rng.normal(size=(h,w))
    def interp(data,res):
        t=np.arange(n)*res/n
        k=t.astype(int)
        f=t-k
        return data[:,k]*(1-f)+data[:,(k+1)%res]*f
    return interp(interp(grid,w).T,h).T


# Brushed titanium with scattered hairline abrasions. Use the same UV scale across links.
base=np.clip(.80+grain(17,21)*.012+grain(20,399)*.023+grain(n,n)*.016,.53,1.)
rgb=np.repeat(base[:,:,None],3,axis=2)
for i in range(180):
    x,y=rng.integers(0,n,2)
    a=rng.uniform(-.95,.95)+(pi/2 if i%3==0 else 0)
    t=np.arange(int(4+rng.exponential(9)))
    xx=(x+t*cos(a)).astype(int)%n
    yy=(y+t*sin(a)).astype(int)%n
    rgb[(yy-1)%n,xx]*=.77
    rgb[yy,xx]=rng.uniform(.88,1.)*np.array([1.,.96,.89])
pixels=np.ones((n,n,4),dtype='float32')
pixels[:,:,:3]=rgb
image=bpy.data.images.new('Titanium',width=n,height=n)
image.pixels.foreach_set(pixels.clip(0,1).ravel())
image.update()
image.pack()


palette={alloy:((.41,.47,.54),.75,.245),edge:((.75,.54,.27),.72,.29),
         slate:((.065,.085,.123),.53,.39),steel:((.21,.26,.33),.62,.35),
         silver:((.53,.59,.65),.74,.26),bronze:((.27,.16,.09),.65,.43),
         dark:((.035,.04,.055),.49,.4),black:((.012,.013,.02),.3,.52),
         lens:((.04,.52,1.),0,.22),iris:((.55,.93,1.),0,.18)}
materials={}
for name,(color,metal,rough) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Roughness'].default_value=rough
    if name == alloy:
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
objects=bake(materials,locations,[alloy,slate,steel,alloy+"_Front",alloy+"_Back"],.00165,1)

bpy.ops.export_scene.gltf(filepath=str(out.parent/'grom'/'grom.glb'),export_format='GLB')
pose.update(json.loads((out/'grom-rest.json').read_text()))
pose_links(objects)
# The GLB is in metres. Only the Godot fist socket is a scaled unit cube.
for side in ('L','R'):
    bpy.data.objects['Fist'+side].scale=(1,1,1)
bpy.data.objects['Torso'].scale=(1.23,1.14,1.26)
bpy.data.objects['Head'].scale=(1.17,)*3
studio('grom.blend')
