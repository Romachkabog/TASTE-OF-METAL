"""Shared Blender tools for rigid robot links. Dimensions in millimetres."""
from pathlib import Path
from math import sin, cos, pi, radians
from collections import defaultdict
import json
from mathutils import Matrix
import bpy
import bmesh
import numpy as np
from mathutils import Vector as V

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


def begin(name):
    global link
    link = name

def bake(materials, locations, rolled, bevel=.0018, segments=2):
    objects=[]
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
        ob.data.materials.append(materials[name.split('_')[0]])
        bpy.context.view_layer.objects.active=ob
        ob.select_set(True)
        if name in rolled:
            mod=ob.modifiers.new('Rolled edges','BEVEL')
            mod.width=bevel
            mod.segments=segments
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
    return objects

pose=json.loads((out/'guard.json').read_text())
convert=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
def transform(key):
    return convert @ Matrix(pose[key]+[[0,0,0,1]]) @ convert.inverted()

def pose_links(objects):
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

def studio(filename):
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
    bpy.ops.wm.save_as_mainfile(filepath=str(out/filename),compress=True)
