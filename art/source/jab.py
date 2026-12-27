"""blender -b -t 2 -P art/source/jab.py (from the project root)."""
from pathlib import Path
import bpy
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 0, 21
scene.render.fps_base = 1
arm = bpy.data.armatures.new("Riveter")
rig = bpy.data.objects.new("Riveter", arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
rig.show_in_front = True
bpy.ops.object.mode_set(mode='EDIT')
# Godot X forward, Y up, Z right. Blender X forward, Z up.
C = Matrix(((1,0,0),(0,0,-1),(0,1,0)))
parts = {}
limits = {}

def link(name, parent, start, end, size, maximum, minimum=None):
    bone = arm.edit_bones.new(name)
    bone.head, bone.tail = C @ Vector(start), C @ Vector(end)
    if parent:
        bone.parent = arm.edit_bones[parent]
    limits[name] = (minimum or tuple(-x for x in maximum), maximum)
    parts[name] = ((bone.head + bone.tail) / 2, size)

link('Pelvis', None, (0,.93,0),(0,1.13,0),(.26,.39,.18),(0,0,0))
link('Torso','Pelvis',(0,1.13,0),(0,1.71,0),(.32,.43,.48),(.66,.82,.68))
link('Head','Torso',(0,1.71,0),(.068,2.03,0),(.26,.27,.25),(.34,.61,.64))
for side, sign in [('L',-1),('R',1)]:
    z = sign*.319
    link('Arm'+side,'Torso',(0,1.60,z),(0,1.25,z),(.14,.14,.30),(.94,1.48,2.56))
    link('Fore'+side,'Arm'+side,(0,1.25,z),(0,.855,z),(.135,.135,.32),(0,0,2.52),(0,0,.025))
    z = sign*.174
    link('Thigh'+side,'Pelvis',(0,1.03,z),(0,.54,z),(.16,.15,.41),(.48,.34,1.52))
    link('Shin'+side,'Thigh'+side,(0,.54,z),(0,.05,z),(.14,.13,.42),(0,0,0),(0,0,-2))
    link('Foot'+side,'Shin'+side,(0,.05,z),(0,-.07,z),(.35,.17,.12),(.42,.34,1.26))
bpy.ops.object.mode_set(mode='OBJECT')
# Rigid metrology mesh only. The game keeps its own modular armour.
items = []
for name,(center,size) in parts.items():
    bpy.ops.mesh.primitive_cube_add(size=1,location=center)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    obj.vertex_groups.new(name=name).add(list(range(8)),1,'REPLACE')
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (.92,.33,.06,1) if name.endswith('R') else (.16,.35,.47,1)
    obj.data.materials.append(mat)
    items.append(obj)
    if name != "Pelvis":
        radius = .122 if name.startswith("Arm") else .081
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=radius,
                                             location=arm.bones[name].head_local)
        pin = bpy.context.object
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        pin.vertex_groups.new(name=name).add(list(range(len(pin.data.vertices))),1,'REPLACE')
        pin.data.materials.append(mat)
        items.append(pin)
for obj in items:
    obj.select_set(True)
bpy.context.view_layer.objects.active = items[0]
bpy.ops.object.join()
mesh = bpy.context.object
mesh.name = 'Gauge'
mesh.parent = rig
mesh.modifiers.new('Rigid','ARMATURE').object = rig
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(island_margin=.008)
bpy.ops.object.mode_set(mode='OBJECT')
# Tick marks in authoring frames. Angle order follows Basis.from_euler (YXZ).
#       frame, shift, drop, waist pitch/yaw/roll, front shoulder/yaw, elbow,
#       rear guard, rear elbow, front hip/knee, rear hip/knee
keys = [
 (0,0,0,-.08,0,0,.32,-.09,2.22,.14,2.50,.52,-.66,.25,-.73),
 (2,.008,-.035,-.035,-.12,-.04,.39,.14,2.34,.62,2.32,.64,-.91,.37,-.91),
 (4,.055,-.052,-.06,-.16,-.05,.60,.29,2.20,.88,2.15,.84,-1.19,.25,-.83),
 (6,.132,-.068,-.21,.31,.06,1.54,.41,1.25,.84,2.20,.92,-1.36,.10,-.78),
 (8,.214,-.054,-.34,.49,.13,2.07,.08,.20,.93,2.19,.83,-1.12,-.05,-.51),
 (9,.245,-.04,-.35,.49,.14,2.13,-.09,.075,.99,2.18,.79,-1.03,-.12,-.38),
 (11,.284,-.055,-.27,.36,.09,1.84,-.03,.54,.91,2.20,.77,-1.05,.08,-.78),
 (13,.31,-.043,-.19,.17,.04,1.05,.02,1.61,.71,2.27,.67,-.94,.34,-1.03),
 (16,.34,-.012,-.11,.02,0,.46,-.08,2.19,.32,2.39,.54,-.74,.33,-.83),
 (19,.35,0,-.08,0,0,.32,-.09,2.22,.14,2.50,.52,-.66,.25,-.73),
 (21,.35,0,-.08,0,0,.32,-.09,2.22,.14,2.50,.52,-.66,.25,-.73)]
def rotate(name,x,y,z):
    p = rig.pose.bones[name]
    lo,hi = limits[name]
    assert all(a <= v <= b for a,v,b in zip(lo,(x,y,z),hi)), name
    p['min_xyz'],p['max_xyz'] = lo,hi
    rest = arm.bones[name].matrix_local.to_3x3()
    m = Matrix.Rotation(y,3,'Y') @ Matrix.Rotation(x,3,'X') @ Matrix.Rotation(z,3,'Z')
    q = (rest.transposed() @ C @ m @ C.transposed() @ rest).to_quaternion()
    q.make_compatible(p.rotation_quaternion)
    p.rotation_quaternion = q
    p.keyframe_insert('rotation_quaternion', frame=f)
for f,shift,drop,pitch,yaw,roll,front,across,bend,back,fold,h,k,l,n in keys:
    root = rig.pose.bones['Pelvis']
    root.location = arm.bones['Pelvis'].matrix_local.to_3x3().transposed() @ Vector((shift,0,drop))
    root.keyframe_insert('location',frame=f)
    rotate('Torso',roll,yaw,pitch)
    rotate('Head',-.4*roll,-.84*yaw,-.91*pitch)
    rotate('ArmR',-.5*roll,across,front)
    rotate('ForeR',0,0,bend)
    rotate('ArmL',roll,.15-1.6*yaw,back)
    rotate('ForeL',0,0,fold)
    for side,hip,knee in [('L',l,n),('R',h,k)]:
        rotate('Thigh'+side,0,0,hip)
        rotate('Shin'+side,0,0,knee)
        rotate('Foot'+side,0,0,-hip-knee)
action = rig.animation_data.action
action.name = 'StepJab'
for curve in action.fcurves:
    for point in curve.keyframe_points:
        point.interpolation = 'BEZIER'
        point.handle_left_type = point.handle_right_type = 'AUTO_CLAMPED'
for label,frame in [('Guard',0),('Load',2),('Step',4),('Reach',9),('Brake',11),('Recover',16),('GuardOut',19)]:
    scene.timeline_markers.new(label,frame=frame)
scene.frame_set(0)
scene.render.fps = 30
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path('art/source/jab.blend').resolve()))
bpy.ops.export_scene.gltf(filepath=str(Path('art/motion/jab.glb').resolve()),
    export_animation_mode='ACTIVE_ACTIONS',export_force_sampling=True,export_frame_range=True)
