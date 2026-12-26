"""Phantom, League middleweight. Run blender -b -t 2 -P art/source/phantom.py.
Local +X faces the opponent. +Y is the robot's left. No weapon or grip.
"""
from pathlib import Path
from math import sin, cos, pi, radians
import sys
import json
import bpy
import numpy as np
from mathutils import Vector as V, Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from forge import (pieces, begin, skin, panel, hull, turned, tube, hinge, conduit, phalanx,
                   bake, pose_links, studio, out, convert, silver, dark, black, steel, bronze)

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
# Riveted kabuto, with a low, folded crown and a hard break at the temples.
dome=[(39,146,147,-9),(89,132,142,-9),(137,102,119,-13),(154,68,76,-16)]
hull(ink,dome,1,12)
for a in range(0,360,30):
    strand(dark,[point(x,y,a,z)+V((dx,0,0)) for z,x,y,dx in dome],2.65)
hull(dark,[(153,66,74,-16),(159,46,53,-16)],.81,8)
tube(steel,(-16,0,158),(-16,0,163),18,8)
# The rear skirt wraps round the ears but leaves a clear opening for the visor.
for z,rx,ry,start in [(-110,186,228,58),(-60,168,200,54),(-14,148,171,50)]:
    panel(ink,[(z,rx,ry,start,360-start,-16),(z+18,rx-8,ry-8,start,360-start,-16),
               (z+59,rx-23,ry-31,start-4,364-start,-13)],9,32,bow=16)
    panel(dark,[(z,rx+1,ry+1,start,360-start,-16),
                (z+5,rx,ry,start,360-start,-16)],4,32,bow=16)
    for a in [start+6,360-start-6,124,236]:
        bolt(point(rx-4,ry-5,a,z+13+16*sin(pi*(a-start)/(360-2*start)))-V((16,0,0)),polar(a),4)
# Recessed optics sit behind a split menpo. Each folded half has a high
# cheek, a diagonal jaw return and a toothed breathing grille at the keel.
hull(black,[(-137,49,44,32),(-102,79,78,26),(-36,110,111,12),
            (32,129,124,14),(70,111,118,10)],.54,16)
def facet(mat,outline,depth=7):
    skin(mat,[[(x-d,y,z) for x,y,z in outline] for d in (0,depth)])

for s in (-1,1):
    tube(steel,(5,105*s,-18),(5,136*s,-18),47,12)
    tube(black,(5,136*s,-18),(5,143*s,-18),34,12)
    tube(edge,(5,142*s,-18),(5,145*s,-18),19,8)
    def plate(mat,points,d=7):
        facet(mat,[(x,y*s,z) for x,y,z in points],d)
    # Broken silhouette from the temple to the point of the chin.
    plate(dark,[(89,122,5),(21,114,-29),(30,99,-83),(96,70,-124),
                (142,61,-110),(146,91,-47)],15)
    plate(steel,[(161,0,-36),(142,72,-46),(126,85,-69),(143,52,-110),
                 (171,0,-137)],14)
    plate(ink,[(162,0,-41),(142,55,-55),(146,50,-101),(169,0,-129)],8)
    plate(steel,[(77,125,23),(121,115,-13),(153,69,-46),(127,84,-76),
                 (85,108,-63)],10)
    plate(dark,[(77,125,23),(38,125,5),(38,114,-33),(85,108,-63)],9)
    plate(silver,[(156,0,-34),(146,73,-40),(120,114,-12),(146,77,-49),
                  (162,0,-42)],5)
    plate(dark,[(139,87,-70),(95,104,-69),(86,84,-100),(125,57,-126),
                (159,44,-111)],10)
    plate(steel,[(170,0,-121),(157,46,-101),(103,78,-108),(116,49,-138),
                 (153,0,-158)],12)
    plate(silver,[(174,0,-120),(160,44,-105),(154,42,-113),(172,0,-131)],6)
    plate(steel,[(164,0,-18),(152,19,-43),(174,0,-108)],6)
    for i in range(4):
        z=-57-13*i
        w=52-4*i
        plate(dark,[(171,6,z),(153+i*2,w,z+8),(154+i*2,w-1,z+14),(172,6,z+5)],7)
    bolt((96,117*s,-27),(.58,.8*s,0),4,silver)
    bolt((119,85*s,-90),(.68,.72*s,0),4)
# Asymmetric optical cluster. A faceted socket, pink bezel and hot centre.
for y,z,r in [(48,3,33),(-25,8,11),(-62,4,10),(-35,-17,10)]:
    p=V((142-abs(y)*.075,y,z))
    w=V((1,y*.003,0)).normalized()
    turned(ink,p-15*w,p+5*w,[(0,1.38*r),(.72,1.38*r),(1,1.21*r)],24)
    tube(edge,p+4*w,p+7*w,r*1.14,24)
    turned(light,p+6*w,p+15*w,[(0,r),(.58,r*.98),(1,r*.69)],24)
    tube(iris,p+14*w,p+16*w,r*.67,24)
# Raised peak and small silver emblem.
# Peak slopes down towards a central beak.
for s in (-1,1):
    plate_top=[(192,0,25),(167,88*s,41),(91,146*s,29),(6,161*s,7)]
    plate_base=[(138,0,70),(115,77*s,71),(61,131*s,59),(4,148*s,46)]
    skin(ink,[[a,b,(b[0]-6,b[1],b[2]-4),(a[0]-8,a[1],a[2]-6)]
              for a,b in zip(plate_top,plate_base)])
    strand(steel,plate_top,2.4)
for s in (-1,1):
    for x,y,z in [(154,46,56),(106,110,50)]:
        bolt((x,y*s,z),(.68,.55*s,.48),4,silver)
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
# Ten independently suspended kusazuri. Rest geometry in pelvis space.
# The skirts start at the belt. The inner surface flares at least 0.06 mm
# per mm of drop, matching the contact planes in PhantomSkirt.gd.
hull(ink,[(19,150,222),(47,151,218),(66,146,201)],.42,24)
for s,side in [(-1,'R'),(1,'L')]:
    for kind in ['Front','Side','Back','Apron','Rear']:
        lateral=kind=='Side'
        corner=kind in ['Apron','Rear']
        sign=-1 if kind in ['Back','Rear'] else 1
        direction=V((0 if lateral else sign,s if lateral or corner else 0,0)).normalized()
        tangent=V((direction.y*s,-direction.x*s,0)) if corner else V((1,0,0)) if lateral else V((0,s,0))
        origin=V((0,146*s,42))+direction*(98 if corner else 89 if lateral else 133)
        def pt(u,h,depth):
            if corner:
                span=(62+.083*h)*u
            elif lateral:
                span=(101+h*.048)*u
            else:
                # Slit at the centre, with a slight taper toward each knee.
                span=4+.076*h+(.5+.5*u)*(206-.032*h)-146
            return origin+tangent*span+direction*(depth+.071*h+9*(1-u*u))+V((0,0,-h))
        def strip(mat,u0,u1,start,end,top,bottom,thickness,n=10):
            rows=[]
            for i in range(n+1):
                u=u0+(u1-u0)*i/n
                dh=7*(1-u*u)
                rows.append([pt(u,h+dh,d) for h,d in [
                    (start,top),(end,bottom),(end,bottom-thickness),(start,top-thickness)]])
            skin(mat+'_'+kind+side,rows)
        layers=6
        step=44 if corner else 47 if lateral else 46
        strip(ink,-.98,.98,0,step*layers-3,6,6,5)
        for i in range(layers):
            h=i*step
            strip(plum,-1,1,h,h+step+2,10,19,7)
            strip(ink,-1,1,h+step-3,h+step+3,19,20,4)
            strip(edge,-1,1,h+step-3,h+step-1,20,21,2)
            for u in [-.94,.94]:
                strip(ink,u-.036,u+.036,h+1,h+step-3,11,20,3,2)
            count=6 if corner else 8
            for j in range(count):
                u=(j-(count-1)*.5)*1.72/count
                strip(black,u-.065,u+.065,h+10,h+31,15,19,4,2)
                if j%2==0:
                    strip(ink,u-.025,u+.025,h,h+step,17,23,4,2)
        for u in ([-.58,.58] if not corner else [0.]):
            start=pt(u,3,14)
            tube(steel+'_'+kind+side,start-21*tangent,start+21*tangent,9,10)
            tube(ink+'_'+kind+side,start-8*tangent,start+8*tangent,11,10)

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
    for i in range(2,5):
        a,b=(-35,119) if s==1 else (-135,-17)
        armour(85-i*61,62,124-2*i,123-i*2,a,b,11,11,-11)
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

# Shape the armour around the unchanged rig. Follow the inboard edge of the
# hip carrier, match both halves of each knee and return to the ankle centre.
sizes={'Thigh':(.84,.80),'Shin':(.88,.82),'Foot':(1.,.88)}
def contour(part,side,x,y,z):
    depth,width=sizes[part]
    t=max(0,min(1,(z+.245)/.49))
    inset={'Thigh':.021+.007*t,'Shin':.021*t,'Foot':0}[part]
    return (x*depth,y*width-inset*(1 if side=='L' else -1),z)

for (link,mat),(vertices,faces) in pieces.items():
    if link[:-1] in sizes:
        vertices[:]=[contour(link[:-1],link[-1],*v) for v in vertices]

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
# Reproduce Godot's guard in Blender without baking the swing into the game meshes.
suspension=json.loads((out/'suspension.json').read_text())
# Only Phantom has this narrower stance. Keep Riveter's guard unchanged.
for part in locations:
    if part in suspension:
        bpy.data.objects[part].matrix_world=convert @ Matrix(suspension[part]+[[0,0,0,1]]) @ convert.inverted()
pivots={}
for ob in objects:
    labels=ob.name.split('_')
    if labels[0]!='Pelvis' or len(labels)!=3:
        continue
    key=labels[2]
    if key not in pivots:
        pivot=bpy.data.objects.new(key,None)
        bpy.context.collection.objects.link(pivot)
        pivot.parent=ob.parent
        pivot.matrix_basis=convert @ Matrix(suspension[key]+[[0,0,0,1]]) @ convert.inverted()
        pivot.empty_display_size=.02
        pivots[key]=pivot
    ob.parent=pivots[key]
studio('phantom.blend')
