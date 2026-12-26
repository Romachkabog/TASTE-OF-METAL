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


def shell(mat,rows):
    # A ridged forging. Each ring specifies the nose, tail and half-span.
    rings=[]
    for z,front,rear,w,*rest in rows:
        dy=rest[0] if rest else 0
        rings.append([(x,y+dy,z) for x,y in [
            (front,0),(.84*front,w*.58),(.39*front,w*.95),(-.28*rear,w),
            (-.81*rear,.70*w),(-rear,.23*w),(-rear,-.23*w),
            (-.81*rear,-.70*w),(-.28*rear,-w),(.39*front,-.95*w),(.84*front,-.58*w)]])
    skin(mat,rings)

def bilateral(mat,rows,s,back):
    sheet(mat,[[(x,y*s,z) for x,y,z in row] for row in rows],(back[0],back[1]*s,back[2]))

def pin(x,y,z,s,r):
    tube(dark,(x,y*s,z),(x,(y+4)*s,z),r,12)
    tube(silver,(x,(y+3)*s,z),(x,(y+6)*s,z),r*.66,6)
    tube(slate,(x,(y+5)*s,z),(x,(y+7)*s,z),r*.34,6)

# Wrap the swept brow into a closed helmet with overlapping cheek and neck guards.
begin('Head')
shell(black,[(-139,66,59,48),(-80,98,93,76),(-13,116,107,91),(66,94,105,89),
             (105,64,69,60)])
shell(slate,[(-53,109,91,79),(19,121,119,99),(68,101,110,95),(106,69,84,66)])
shell(alloy,[(38,129,131,126),(80,111,124,119),(117,76,94,91),
             (138,37,63,53),(142,12,30,20)])
fold(dark,[[(139,0,-32),(119,49,-22),(64,93,5)],
           [(139,0,31),(118,51,48),(54,97,73)]],-22)
fold(alloy,[[(151,0,1),(129,46,26),(81,103,44),(-15,135,49)],
            [(148,0,20),(128,45,43),(88,97,62),(-7,128,73)],
            [(104,0,99),(86,39,95),(51,84,101),(-26,106,108)]],-15)
fold(alloy,[[(104,0,-160),(91,28,-147),(70,49,-119)],
            [(144,0,-72),(120,54,-66),(89,73,-46)],
            [(150,0,-16),(127,47,-7),(91,74,10)]],-25)
fold(steel,[[(108,0,-159),(103,9,-153)],[(148,0,-71),(142,10,-70)],
            [(152,0,9),(144,9,1)]],-10)
for s in sides:
    # Paired narrow light guides with a dark return around the temples.
    bilateral(lens,[[(144,10,-9),(127,45,3),(90,72,24)],
                    [(144,10,-4),(128,45,15),(91,72,29)]],s,(-9,0,0))
    line(iris,[(145,14*s,-5),(129,44*s,10),(103,64*s,22)],1.9)
    # Deep temple shell. The rear facets close along the sagittal seam.
    bilateral(slate,[[(71,46,-113),(55,78,-110),(4,107,-97),(-99,108,-96),(-134,0,-103)],
                     [(98,64,5),(75,96,7),(9,127,11),(-97,113,12),(-138,0,10)],
                     [(84,67,48),(54,109,66),(-5,123,71),(-87,105,66),(-130,0,62)]],s,(-9,-12,0))
    bilateral(alloy,[[(86,75,13),(65,113,8),(-17,139,7),(-97,122,10),(-145,56,7),(-148,0,7)],
                     [(88,75,43),(66,119,50),(-13,137,56),(-99,118,53),(-143,55,45),(-145,0,45)],
                     [(76,68,67),(50,99,89),(-14,117,103),(-80,98,94),(-116,53,84),(-125,0,78)]],
              s,(-1,-18,-9))
    # Three tapered lames overlap from ear level to the nape.
    for i in range(3):
        z=16-i*39
        def cheek(d,h):
            return [(89-i*9,85+i*2+d*.5,z+h-7),(54-i*7,115+i*4+d,z+h-6),
                    (4-i*5,132+i*6+d,z+h-2),(-79,130+i*6+d,z+h-10),
                    (-130-i*8,99+i*5+d,z+h-20),(-149-i*7,42+d,z+h-24),
                    (-151-i*7,0,z+h-24)]
        bilateral(dark,[cheek(5,-44),cheek(0,-29)],s,(6,-13,4))
        bilateral(alloy,[cheek(9,-37),cheek(9,-29),cheek(0,6)],s,(7,-15,2))
        line(steel,[(x,y*s,h) for x,y,h in cheek(9,-37)[:6]],2.3)
        stud((-78,(139+i*6)*s,z-36),(0,s,0),3.7,True)
    # Continuous jaw guards with a dark slot separating them from the mask.
    bilateral(alloy,[[(76,37,-126),(68,57,-137),(19,101,-119),(-25,118,-116)],
                     [(95,65,-51),(84,91,-57),(39,123,-57),(-6,140,-52)],
                     [(102,65,6),(90,88,18),(43,122,27),(-12,138,39)]],s,(-16,-11,0))
    line(slate,[(105,67*s,6),(97,67*s,-51),(78,39*s,-125)],4.4)
    line(silver,[(91,89*s,18),(85,92*s,-58),(68,58*s,-136)],2.8)
    for i in range(3):
        line(dark,[(79-3*i,(90-4*i)*s,-66-13*i),(54-3*i,(111-5*i)*s,-58-13*i)],3)
    line(edge,[(90,102*s,45),(66,120*s,52),(-13,139*s,58),(-99,120*s,55)],2)
    stud((47,125*s,5),(.48,s,0),5,True)
    # The split crest sweeps up from the centre of the brow.
    bilateral(alloy,[[(144,4,19),(148,14,24),(130,40,40)],
                     [(123,23,52),(127,51,69),(90,79,79)],
                     [(64,68,106),(76,89,115),(43,99,122)],
                     [(-11,97,166),(-9,102,174),(-19,104,166)]],s,(-15,-4,1))
    line(steel,[(145,5*s,20),(124,24*s,51),(65,68*s,106),(-11,98*s,166)],3)
    line(edge,[(130,41*s,40),(91,80*s,79),(45,100*s,122)],2)

begin('Torso')
# Armoured clavicles carry the width. The hydraulic lower trunk is inset.
shell(black,[(-323,73,78,87),(-213,84,82,97),(-133,110,98,122),
             (-36,124,127,170),(99,160,151,233),(186,147,146,238),(243,95,85,126)])
tube(black,(0,0,220),(0,0,371),71,16)
# A recessed gorget closes the open neck without moving the head socket.
shell(dark,[(192,134,116,137),(269,124,122,128),(313,102,108,115)])
fold(steel,[[(161,0,164),(147,72,195),(104,124,218)],
            [(156,0,234),(144,65,247),(97,120,278)],
            [(129,0,270),(111,68,281),(60,110,307)]],-30)
fold(slate,[[(150,0,251),(118,71,275),(58,112,298)],
            [(130,0,275),(109,64,291),(57,108,315)]],-18)
line(silver,[(58,-107,316),(110,-64,292),(131,0,276),(110,64,292),(58,107,316)],3)
for s in sides:
    tube(slate,(-81,103*s,264),(35,103*s,281),36,12)
    bilateral(steel,[[(-133,0,202),(-126,87,215),(-86,170,213)],
                    [(-131,0,303),(-115,83,299),(-61,139,286)]],s,(26,-2,0))
    conduit([(-100,59*s,262),(-94,66*s,335),(-46,74*s,362)],12)
    bilateral(steel,[[(108,66,273),(85,117,278),(22,137,284)],
                     [(109,67,291),(79,117,303),(29,138,313)]],s,(-9,-12,-12))
    line(silver,[(111,64*s,293),(80,117*s,305),(32,139*s,314)],3.5)
for z in range(252,366,24):
    tube(steel,(0,0,z),(0,0,z+10),81,16)
for i in range(4):
    z=-266+45*i
    w=76+6*i
    shell(slate,[(z-43,98,86,w),(z-3,105,100,w+8),(z+6,91,94,w)])
    fold(steel,[[(119,0,z-53),(108,39,z-45),(91,w,z-19)],
                [(128,0,z-19),(122,42,z-13),(96,w+5,z+8)]],-20)
    line(silver,[(92,-w,z-19),(120,0,z-53),(92,w,z-19)],2.3)
# Cross-axis lumbar transmission, visible through the gap above the belt.
tube(dark,(82,-128,-227),(82,128,-227),37,20)
for s in sides:
    for y,r,m in [(72,35,steel),(82,37,silver),(96,36,dark),(112,32,steel)]:
        tube(m,(82,(y-7)*s,-227),(82,(y+7)*s,-227),r,16)
    tube(black,(0,181*s,180),(0,332*s,180),87,16)
    tube(steel,(0,244*s,180),(0,288*s,180),99,16)
    for y in [265,292,309]:
        tube(slate,(0,(y-3)*s,180),(0,(y+4)*s,180),101 if y<290 else 86,16)
    jack((45,105*s,-250),(88,163*s,-44),19)
    jack((-47,91*s,-267),(-81,162*s,-21),17)
    conduit([(32,109*s,-181),(12,129*s,-78),(13,191*s,18)],13)
    # Floating ribs alternate the pale breastplate with black oblique plates.
    for i in range(4):
        z=-195+58*i
        w=123+23*i
        bilateral(slate,[[(51,w-12,z-40),(2,w,z-21),(-88,w-27,z+32)],
                         [(83,w+3,z+6),(8,w+27,z+40),(-105,w-13,z+98)]],s,(0,-31,-2))
        line(steel,[(52,(w-11)*s,z-40),(2,(w+2)*s,z-21),(-88,(w-25)*s,z+32)],4)
        pin(2,w+8,z+5,s,9)
    bilateral(alloy,[[(96,97,-241),(53,131,-214),(-32,132,-211)],
                     [(107,117,-202),(78,158,-148),(-14,144,-149)],
                     [(111,145,-122),(86,167,-106),(-7,157,-89)]],s,(-14,-18,0))
    # Collar slopes directly down from the neck guard to the shoulder root.
    bilateral(alloy,[[(143,40,193),(135,151,208),(79,254,214),(-96,242,212)],
                     [(102,78,278),(83,149,292),(55,237,259),(-105,220,254)],
                     [(22,87,319),(-6,140,313),(-32,216,270),(-114,164,258)]],s,(0,-9,-38))
    bilateral(slate,[[(152,151,225),(130,199,217),(101,244,214)],
                     [(119,153,269),(104,201,253),(77,246,247)]],s,(-29,-4,-3))
    for j in range(4):
        y=157+20*j
        line(steel,[(150-j*10,y*s,227),(120-j*9,(y+3)*s,264-j*4)],4)
    line(silver,[(103,80*s,278),(85,149*s,292),(57,237*s,259)],3)
    tube(slate,(84,85*s,-60),(84,171*s,-60),26,12)
    tube(steel,(84,141*s,-60),(84,158*s,-60),30,10)
    pin(84,171,-60,s,14)
    jack((-112,70*s,-153),(-145,166*s,148),16)
    for z,y,x in [(-148,70,-110),(146,166,-143)]:
        tube(steel,(x+39,y*s,z),(x-22,y*s,z),30,10)
        stud((x-22,y*s,z),(-1,0,0),11,True)

# Interlocking pectoral plates with a high outside corner and a deep central V.
for i,(z,x,w,rise) in enumerate([(89,222,271,102),(15,211,256,108),(-52,181,215,100),(-107,145,152,79)]):
    def chest(dx,dz):
        return [(x+dx,0,z+dz),(x+dx-19,.31*w,z+dz+rise*.27),
                (x+dx-42,.66*w,z+dz+rise*.52),(x+dx-89,.89*w,z+dz+rise*.69),
                (x+dx-149,w,z+dz+rise)]
    top=chest(-18,77 if i<2 else 66)
    if i==0:
        top=[(159,0,201),(153,80,223),(126,153,242),(80,228,237),(26,254,245)]
    fold(slate,[chest(-9,-17),chest(-6,19)],-32)
    fold(alloy,[chest(0,0),chest(4,17),top],-28)
    fold(silver,[chest(1,0),chest(3,5)],-6)
    for s in sides:
        stud((x-42,w*.66*s,z+rise*.52+16),(1,.6*s,0),4,True)
for s in sides:
    bilateral(dark,[[(216,91,139),(190,172,168),(145,212,186)],
                    [(201,91,159),(173,172,191),(127,223,213)]],s,(-14,-4,0))
    line(lens,[(211,104*s,151),(189,164*s,173)],2.7)
    line(steel,[(201,92*s,161),(174,172*s,193),(128,223*s,214)],3.5)
# A narrow lightning insignia follows the centre seam.
fold(slate,[[(221,0,40),(215,11,54)],[(233,0,109),(220,30,126)],
            [(207,0,158),(201,21,148)]],-22)
line(lens,[(218,0,143),(230,-8,103),(232,8,105),(224,-2,67)],3)
for i in range(6):
    z=-180+i*66
    w=min(240,103+i*30)
    d=min(174,118+i*15)
    fold(alloy if i>2 else steel,[[(-d,0,z-25),(-d+17,w*.60,z-11),(-66,w,z+6)],
            [(-d-7,0,z+19),(-d+4,w*.63,z+38),(-57,w+11,z+67)]],27)
    tube(dark,(-d-9,0,z-28),(-d-9,0,z+20),17,8)
    for s in sides:
        stud((-d-3,34*s,z),(-1,0,0),5,True)

begin('Pelvis')
shell(black,[(-79,82,86,151),(-29,109,91,188),(64,121,117,166),(118,87,91,118)])
shell(slate,[(-12,135,118,184),(43,148,136,209),(88,113,113,168),(119,90,84,119)])
for s in sides:
    tube(dark,(0,76*s,0),(0,173*s,0),79,16)
    bilateral(alloy,[[(167,0,21),(145,92,42),(77,171,94),(-56,189,90)],
                     [(151,0,61),(132,77,82),(61,159,136),(-64,169,121)]],s,(-15,-12,0))
    jack((-47,153*s,54),(13,108*s,150),14)
    bilateral(steel,[[(-151,0,38),(-117,112,82),(-36,166,77)],
                    [(-123,0,98),(-98,104,144),(-35,124,133)]],s,(20,-5,0))
    bilateral(slate,[[(41,125,23),(15,191,0),(-70,143,41)],
                     [(51,104,118),(-3,151,98),(-81,117,131)]],s,(0,-19,0))
    tube(steel,(0,138*s,2),(0,194*s,2),87,12)
    pin(0,193,2,s,42)
    pin(4,182,74,s,19)
fold(steel,[[(176,0,32),(153,40,52)],[(159,0,121),(136,43,113)]],-21)
# An extra 4 mm of clearance for the longer thigh links.
for sign,group in [(1,'Front'),(-1,'Back')]:
    for i in range(8):
        z=37-i*52
        x=sign*(178+i*3.4)
        w=135-6*i
        def apron(d,h):
            return [(x+sign*(d+39),0,z+h-33),(x+sign*(d+31),w*.45,z+h-24),
                    (x+sign*(d+14),w*.87,z+h-9),(x+sign*d,w,z+h)]
        fold(slate+'_'+group,[apron(-4,-63),apron(-4,3)],-10*sign)
        fold(alloy+'_'+group,[apron(8,-53),apron(10,-43),apron(0,3)],-10*sign)
        fold(silver+'_'+group,[apron(10,-51),apron(11,-47)],-5*sign)

for s,side in [(-1,'R'),(1,'L')]:
    for part,y,z in [('Arm',386,1628),('Fore',386,1255),('Fist',386,1058),
                     ('Thigh',174,840),('Shin',174,350),('Foot',174,60)]:
        locations[part+side]=(0,s*y,z)
    begin('Arm'+side)
    hinge(0,175,0,95,84,s)
    shell(dark,[(70,73,71,79),(146,109,94,98),(202,103,103,97),(261,69,72,62)])
    bilateral(steel,[[(35,56,63),(26,88,67),(-76,86,91)],
                     [(67,68,161),(11,128,131),(-74,105,143)]],s,(-4,-14,0))
    shell(slate,[(-130,51,54,49),(-35,71,68,67),(59,79,79,72),(142,78,79,78),
                 (203,79,81,75),(254,62,69,55)])
    tube(dark,(0,0,-169),(0,0,-74),48)
    for d in sides:
        jack((-38,39*d,-117),(-64,49*d,108),12)
    # The upper arm is cut back on the inside of the elbow.
    bilateral(alloy,[[(65,-18,-89),(74,11,-83),(43,49,-66),(-13,62,-57)],
                     [(56,-53,7),(99,5,-18),(70,67,0),(-29,80,23)],
                     [(56,-59,77),(104,2,91),(63,74,113),(-50,83,116)],
                     [(56,-43,139),(81,0,166),(49,64,181),(-45,64,165)]],s,(-23,-4,0))
    line(silver,[(75,10*s,-83),(101,5*s,-17),(105,2*s,90)],2.3)
    line(steel,[(44,51*s,-65),(71,68*s,3),(64,76*s,110)],4)
    pin(9,74,1,s,9)
    # The top cap bridges the shoulder bearing and the outer shingle stack.
    bilateral(alloy,[[(91,-67,155),(115,10,135),(96,66,129),(-77,78,133),(-101,-26,163)],
                     [(87,-63,222),(104,9,231),(94,83,218),(-85,91,213),(-104,-17,230)],
                     [(39,-64,267),(54,-5,290),(45,69,273),(-52,73,276),(-67,-2,269)]],s,(0,0,-22))
    bilateral(slate,[[(77,-54,97),(115,0,112),(99,64,124)],
                     [(87,-61,155),(122,1,152),(106,59,157)]],s,(-23,0,0))
    line(silver,[(78,-55*s,100),(115,s,114),(99,61*s,125)],3)
    bilateral(alloy,[[(105,-39,140),(122,9,147),(109,54,170)],
                     [(105,-48,199),(126,10,200),(108,60,208)],
                     [(83,-35,252),(91,4,270),(83,48,258)]],s,(-23,0,0))
    stud((123,6*s,167),(1,0,0),5,True)
    # Narrow chamfered scales run from the top of the deltoid to mid-biceps.
    for i in range(7):
        z=286-i*35
        w=[65,94,113,119,117,109,97][i]
        y=[49,92,123,144,157,166,171][i]
        advance=[49,38,27,19,14,10,7][i]
        def arch(d,h):
            return [(w*k,(y+r+d)*s,z+h-drop)
                    for k,r,drop in [(1,-81,20),(.94,-47,11),(.63,-12,2),
                                     (0,0,0),(-.58,-10,2),(-.92,-43,12),(-1,-78,21)]]
        sheet(alloy,[arch(advance,-39),arch(advance+1,-30),arch(0,4)],(0,-15*s,-8))
        sheet(slate,[arch(advance-1,-44),arch(advance-3,-36)],(0,-15*s,-5))
        sheet(silver,[arch(advance+1,-38),arch(advance+2,-34)],(0,-6*s,0))
        for d in sides:
            a=(d*w,s*(y+advance-61),z-40)
            tube(steel,(d*(w-17),a[1],a[2]),a,14,5)
            stud(a,(d,0,0),5,True)
    # Captive pins, elbow cuff and exposed piston stops.
    for d in sides:
        jack((27,d*42,-126),(41,d*55,-35),10)
        tube(steel,(41,d*33,-36),(41,d*62,-36),13,10)
        pin(41,61,-36,d,8)
    tube(slate,(0,0,-134),(0,0,-98),59,12)
    hinge(0,-175,0,62,67,s)
    fold(steel,[[(69,0,-202),(53,44,-195)],[(77,0,-159),(65,56,-153)],
                [(59,0,-127),(52,38,-136)]],-16)
    begin('Fore'+side)
    tube(black,(0,0,-160),(0,0,198),45,14)
    shell(dark,[(86,64,74,63),(135,58,56,60),(173,48,46,46)])
    for z in [122,143,-111,-94]:
        tube(steel,(0,0,z),(0,0,z+10),57,14)
    shell(slate,[(-95,53,52,54),(-24,64,62,67),(77,68,71,73),(115,56,60,54)])
    # Tapered main vambrace, proud at the elbow with an exposed flexor rail.
    fold(alloy,[[(-63,0,-114),(-44,42,-89),(-10,52,-76)],
                [(-88,0,-8),(-69,50,5),(-12,74,-4)],
                [(-101,0,82),(-74,61,97),(-19,87,82)],
                [(-86,0,153),(-61,48,143),(-14,65,112)]],30)
    line(silver,[(-65,0,-113),(-90,0,-6),(-103,0,82),(-87,0,152)],2.7)
    for d in sides:
        bilateral(alloy,[[(-26,52,-80),(19,54,-87),(43,36,-86)],
                         [(-45,67,20),(25,78,6),(62,48,-7)],
                         [(-48,77,93),(36,81,105),(66,47,119)]],d,(0,-19,0))
        line(dark,[(-23,56*d,-76),(-41,71*d,15),(-44,81*d,96)],3)
        pin(2,79,69,d,9)
        jack((46,26*d,-86),(69,36*d,129),11)
    for d in sides:
        line(steel,[(-73,35*d,125),(-59,51*d,114),(-26,65*d,105)],3)
        for i in range(3):
            z=47-18*i
            line(slate,[(2,(80-2*i)*d,z),(31,(74-2*i)*d,z-12),(50,(59-2*i)*d,z-19)],3)
    tube(dark,(0,0,-113),(0,0,-90),62,12)
    tube(silver,(0,0,-109),(0,0,-102),64,12)
    begin('Fist'+side)
    # Retain the calibrated knuckle planes and 203 mm collision envelope.
    shell(black,[(-69,52,65,86),(-28,57,79,82),(28,54,68,69),(65,45,48,46)])
    tube(slate,(0,0,43),(0,0,95),52)
    tube(steel,(0,0,69),(0,0,81),56)
    for i in range(4):
        y=s*(i-1.5)*47
        phalanx(steel,(-81,y,-28),(-54,y*.62,44),20,12)
        line(alloy,[(-92,y,-18),(-86,y*.83,6),(-64,y*.66,37)],4)
    for i in range(4):
        y=s*(i-1.5)*49
        z=-74.5+(5 if i==3 else 0)
        digit=slate+'_Finger'+str(i)
        phalanx(digit,(-65,y,z),(14,y,z),23,27)
        phalanx(digit,(19,y,z+1),(76,y,z+6),22,23)
        phalanx(digit,(77,y,z+8),(77,y,-19),22,22)
        phalanx(digit,(-70,y,z+3),(-74,y,-6),22,21)
        phalanx(slate,(71,y,-32),(60,y,-1),18,15)
        for x,r in [(16,21),(-65,22)]:
            tube(black,(x,y-24,z+3),(x,y+24,z+3),r,16)
            tube(steel,(x,y-24.4,z+3),(x,y+24.4,z+3),r*.63,12)
        tube(dark,(-91,y,z+21),(-97,y,z+21),10,10)
        tube(steel,(-96,y,z+21),(-98,y,z+21),6,10)
        phalanx(steel,(-82,y,z+2),(-90,y,-37),16,6)
    thumb=slate+'_Thumb'
    tube(dark,(38,-43*s,30),(38,-89*s,30),24)
    tube(edge,(38,-88*s,30),(38,-93*s,30),15)
    phalanx(thumb,(20,-s*66,50),(68,-s*64,28),24,23)
    phalanx(thumb,(73,-s*61,24),(78,-s*16,22),22,21,(0,0,1))
    phalanx(thumb,(76,-s*9,19),(64,s*35,16),19,19,(0,0,1))
    tube(black,(74,-s*19,21),(73,-s*5,21),18)
    stud((96,-s*35,22),(1,0,0),3)

    begin('Thigh'+side)
    hinge(0,245,0,81,72,s)
    # Short hip shield follows the femur through the step.
    bilateral(steel,[[(83,3,111),(66,75,120),(6,113,151),(-80,59,114)],
                     [(81,7,193),(56,73,204),(9,94,222),(-66,65,196)],
                     [(71,6,238),(52,59,260),(4,95,271),(-58,61,249)]],s,(-10,-13,0))
    line(silver,[(81,8*s,195),(56,74*s,206),(10,95*s,223)],3)
    shell(slate,[(-212,61,65,66),(-131,85,79,79),(37,97,96,98),(162,83,80,81),
                 (210,62,60,65)])
    for d in sides:
        jack((-57,48*d,-156),(-72,59*d,151),16)
    # Flared outside quads and a recessed, angled inside return.
    shell(alloy,[(-174,91,67,74),(-97,104,101,91,-6*s),(12,128,112,112),
                 (112,99,106,108),(169,73,71,81)])
    bilateral(alloy,[[(91,11,-99),(81,58,-76),(21,97,-43),(-84,65,-36)],
                     [(121,7,26),(106,69,32),(25,133,44),(-97,67,26)],
                     [(89,12,135),(74,62,153),(18,110,164),(-78,72,150)],
                     [(61,25,177),(29,65,190),(-1,81,194),(-62,58,188)]],s,(-11,-17,-4))
    line(steel,[(83,60*s,-75),(108,70*s,30),(76,63*s,152)],3.7)
    line(slate,[(96,12*s,-105),(67,52*s,-126),(14,87*s,-90)],4)
    for z in range(-39,12,18):
        line(dark,[(89,69*s,z),(73,90*s,z+1),(56,106*s,z+9)],4)
    tube(slate,(13,100*s,64),(13,134*s,64),35,18)
    tube(steel,(13,132*s,64),(13,138*s,64),30,18)
    pin(13,137,64,s,20)
    # Knee plates attach to the femur and leave the hinge exposed below.
    hinge(0,-245,0,76,83,s)
    fold(steel,[[(91,0,-317),(62,48,-280),(24,75,-259)],
                [(117,0,-224),(94,60,-222),(36,91,-218)],
                [(89,0,-172),(76,61,-187),(33,74,-167)]],-27)
    fold(alloy,[[(120,0,-226),(94,61,-221),(49,84,-213)],
                [(115,0,-196),(94,66,-189),(38,88,-180)],
                [(98,0,-172),(70,53,-163),(31,73,-149)]],-23)
    for d in sides:
        line(dark,[(95,18*d,-292),(102,44*d,-246),(94,60*d,-224)],3)
        stud((86,41*d,-258),(1,.5*d,-.3),7,True)
    begin('Shin'+side)
    tube(black,(0,0,-232),(0,0,220),50,16)
    tube(steel,(0,0,157),(0,0,200),63,12)
    shell(slate,[(-153,59,61,54),(-31,77,91,71),(109,81,104,82),(188,55,61,68)])
    # Fullest at the top of the calf, then split to reveal the ankle pistons.
    bilateral(alloy,[[(41,37,-160),(8,55,-149),(-58,45,-112),(-74,7,-112)],
                     [(84,45,-38),(13,88,-14),(-68,81,-26),(-122,6,6)],
                     [(96,53,53),(22,112,54),(-85,101,84),(-145,0,88)],
                     [(86,43,131),(12,94,153),(-75,84,150),(-109,6,129)],
                     [(53,41,194),(-6,71,191),(-57,58,177),(-87,4,162)]],s,(-5,-19,0))
    fold(alloy,[[(63,0,-95),(56,34,-163),(19,55,-161)],
                [(104,0,17),(90,49,11),(54,82,24)],
                [(105,0,109),(89,55,105),(54,83,113)],
                [(72,0,181),(61,42,174),(28,78,176)]],-24)
    line(silver,[(64,0,-95),(105,0,17),(106,0,109),(73,0,181)],2.5)
    line(slate,[(21,56*s,-155),(55,85*s,23),(56,86*s,113),(28,78*s,172)],4.3)
    for d in sides:
        jack((48,38*d,-237),(61,24*d,-94),13)
        jack((-48,47*d,-206),(-81,59*d,-26),14)
        tube(slate,(-81,22*d,-26),(-81,68*d,-26),18,12)
        pin(-81,68,-26,d,12)
    for i in range(3):
        z=7+i*28
        line(dark,[(-121-i*6,7*s,z),(-78,90*s,z-15),(-43,102*s,z-31)],5)
    hinge(0,-245,0,60,75,s)
    begin('Foot'+side)
    # Faceted sabatons over flat soles, independent heel and instep mechanics.
    shell(black,[(-60,192,159,99),(-44,204,172,111),(-30,200,170,109)])
    shell(steel,[(-38,204,170,111),(-18,200,169,109),(9,139,145,86),(46,62,61,73)])
    shell(dark,[(2,112,131,84),(34,80,93,76),(63,48,54,67)])
    for d in sides:
        bilateral(alloy,[[(186,34,-38),(94,97,-37),(-5,111,-38),(-137,80,-34)],
                         [(161,38,7),(70,91,18),(-10,96,38),(-130,73,12)]],d,(-14,-17,0))
        jack((119,62*d,7),(31,54*d,77),13)
        pin(-13,99,2,d,16)
        line(steel,[(104,78*d,3),(37,80*d,49),(7,85*d,59)],5)
    fold(alloy,[[(208,0,-31),(182,63,-29),(136,86,-30)],
                [(189,0,2),(159,60,7),(106,86,3)],
                [(101,0,36),(74,53,34),(67,73,21)]],-22)
    for y in [-57,-19,19,57]:
        x=203-abs(y)*.38
        phalanx(alloy,(x+7,y,-41),(x-22,y,6),17,11)
        line(slate,[(x+14,y,-38),(x-14,y,7)],2.7)
    hull(alloy,[(-31,43,79,-125),(9,48,75,-116),(45,33,54,-109)],.58,10)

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
objects=bake(materials,locations,[alloy,slate,steel,alloy+"_Front",alloy+"_Back"],.0015,1)

bpy.ops.export_scene.gltf(filepath=str(out.parent/'grom'/'grom.glb'),export_format='GLB')
pose.update(json.loads((out/'grom-rest.json').read_text()))
pose_links(objects)
# The GLB is in metres. Only the Godot fist socket is a scaled unit cube.
for side in ('L','R'):
    bpy.data.objects['Fist'+side].scale=(1,1,1)
    for link in ('Thigh','Shin'):
        bpy.data.objects[link+side].scale=(1,1,540/490)
bpy.data.objects['Torso'].scale=(1.23,1.14,1.26-.10/.838)
bpy.data.objects['Head'].scale=(1.17,)*3
studio('grom.blend')
