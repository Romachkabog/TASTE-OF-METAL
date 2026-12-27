# Recovery stand only. Keep the arm solver usable without the unrecovered GLB.
extends "res://scripts/ActiveRig.gd"

const CLIP_PATH := "res://art/motion/jab.glb"
var clip_enabled := true
var tree: AnimationTree
var skeleton: Skeleton3D
var contact_offset := Vector3.ZERO
var guard_offset := Vector3.ZERO
var ik_weight := 0.
var blend := 0.
var interrupted := false
var travel := 0.
var stride_weight := 0.
var sample_time := 0.


func bind_clip() -> void:
	var scene := load(CLIP_PATH) as PackedScene
	var model := scene.instantiate() as Node3D
	add_child(model)
	model.hide()
	skeleton = model.get_node("Riveter/Skeleton3D")
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	var track := AnimationNodeAnimation.new()
	track.animation = player.get_animation_list()[0]
	var graph := AnimationNodeBlendTree.new()
	graph.add_node("jab", track)
	graph.add_node("phase", AnimationNodeTimeSeek.new())
	graph.connect_node("phase", 0, "jab")
	graph.connect_node("output", 0, "phase")
	tree = AnimationTree.new()
	tree.tree_root = graph
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true


func sample_clip(seconds: float) -> void:
	sample_time = clampf(seconds, 0., .70)
	if not is_instance_valid(tree):
		if not ResourceLoader.exists(CLIP_PATH):
			return
		bind_clip()
	tree.set("parameters/phase/seek_request", sample_time)
	tree.advance(0.)


func rotation_goal(part: StringName) -> Basis:
	var i := skeleton.find_bone(part)
	var rest := skeleton.get_bone_global_rest(i).basis.orthonormalized()
	var delta := skeleton.get_bone_rest(i).basis.inverse() * Basis(skeleton.get_bone_pose_rotation(i))
	return (rest * delta * rest.inverse()).orthonormalized()


func uses_jab() -> bool:
	return (clip_enabled and kit and attacking and upright() and hand == "R"
		and hand == lead_hand and technique == Punch.STEP_JAB and high_target
		and not feint and not interrupted and not yielding and working("ArmR"))


func shoulder_origin() -> Vector3:
	return torso.position + torso.basis * Vector3(0, .18 * kit.core_scale().y, kit.shoulder_span())


func glove_offset() -> Vector3:
	return to_local(get_node("ForeR/Glove").global_position) - shoulder_origin()


func attack_motion(dt: float) -> float:
	blend = 0.
	travel = 0.
	stride_weight = 0.
	var before := strike_time
	if before == 0.:
		interrupted = false
	var reach := super(dt)
	if not uses_jab():
		return reach
	if before == 0.:
		sample_clip(0.)
		guard_offset = glove_offset()
	if connected or brace_time_left > 0.:
		return reach
	var draw := Punch.draw(technique, true)
	var duration := kit.duration(1, 1) * Punch.duration_scale(technique, true)
	var seconds := .125 * strike_time / draw
	if strike_time > draw:
		seconds = .125 + .175 * (strike_time - draw) / duration
	if release_time >= 0.:
		seconds = .30 + .40 * (strike_time - release_time) / (B.JAB_RETURN + .10)
	var root := skeleton.find_bone("Pelvis") if is_instance_valid(skeleton) else -1
	var last := skeleton.get_bone_pose_position(root).x if root >= 0 else 0.
	sample_clip(seconds)
	var grounded := Motion.supported(self)
	stride_weight = (1. if grounded else .25) * smoothstep(0., .065, seconds) * (1. - smoothstep(.44, .64, seconds))
	if root >= 0:
		if strike_time < draw + duration and grounded:
			travel = clampf((skeleton.get_bone_pose_position(root).x - last) / dt, 0., .85)
		blend = stride_weight
	elif grounded and strike_time < draw + duration:
		# Without root keys, build pressure gradually and brake before extension.
		travel = .85 * smoothstep(.02, .10, seconds) * (1. - smoothstep(.21, .30, seconds))
	return reach


func travel_request() -> Vector2:
	var request := super()
	if stride_weight > 0. and request.x >= 0.:
		request.x = lerpf(request.x, travel, stride_weight) * minf(1., step_rate / shoulder_rates["R"])
	return request


func servo(joint: Generic6DOFJoint3D, relative: Basis, target: Basis, gain: float) -> void:
	if blend > 0. and attacking and upright():
		var part := joint.node_b.get_name(joint.node_b.get_name_count() - 1)
		var weight := .15
		if part == &"Torso":
			weight = .39
		elif part == &"ArmR":
			weight = 0.
		elif part == &"ArmL":
			weight = .34
		elif part in [&"ThighL", &"ThighR", &"FootL", &"FootR"]:
			weight = .12 if feet.swing != 0 else 0.
		target = target.slerp(rotation_goal(part), blend * weight)
	if joint == waist and stride_weight > 0. and blend == 0.:
		var drive := smoothstep(.12, .29, sample_time)
		# A loaded lead arm needs the trunk to initiate the lift.
		var load_ratio := maxf(0., 1. - shoulder_rates["R"])
		var lift := smoothstep(.015, .105, sample_time) * (1. - drive)
		var roll := .10 * drive - .55 * load_ratio * lift
		var twist := lerpf(-.14, .48, drive) + .55 * load_ratio * lift
		var chest := Basis.from_euler(Vector3(roll, twist, -.08 - .09 * drive))
		target = target.slerp(chest, stride_weight * .39)
	if ik_weight > 0. and joint == shoulders.get("R"):
		var frame: Basis = joint.get_meta("arm_bind") * relative.inverse()
		var axes := Basis.IDENTITY.slerp(frame, ik_weight)
		target = axes * target
		relative = axes * relative
	super(joint, relative, target, gain)


func aim(reach: float) -> void:
	super(reach)
	ik_weight = 0.
	if not uses_jab():
		return
	if blend > 0.:
		var rear := clampf(rotation_goal("ForeL").get_euler().z, .025, 2.52)
		targets["ForeL"] = lerpf(targets["ForeL"], targets["ArmL"] + rear, blend * .34)
	var pull := strike_time - release_time if release_time >= 0. else 0.
	ik_weight = smoothstep(0., .05, strike_time) * (1. - smoothstep(.20, .33, pull))
	var a := B.UPPER_ARM
	var b := B.LOWER_ARM
	var direction := (punch_point - shoulder_origin()).normalized()
	var lag := maxf(0., 1. - shoulder_rates["R"])
	direction = direction.rotated(Vector3.BACK, B.VISOR_BIAS + .48 * lag)
	var progress := smoothstep(.105, .27, sample_time) * (1. - smoothstep(.32, .59, sample_time))
	var offset := guard_offset.lerp(direction * (a + b - .004), progress)
	if connected:
		offset = contact_offset.lerp(guard_offset, smoothstep(.02, .24, pull))
	var goal := pelvis.basis.inverse() * offset
	var yaw := clampf(atan2(-goal.z, goal.x), -.98, .98)
	var cosine := (goal.length_squared() - a * a - b * b) / (2. * a * b)
	var bend := clampf(acos(clampf(cosine, -1., 1.)), .025, 2.52)
	var elevation := atan2(goal.y, Vector2(goal.x, goal.z).length())
	var pitch := elevation + PI / 2. - atan2(b * sin(bend), a + b * cos(bend))
	var old_bend: float = targets["ForeR"] - targets["ArmR"]
	targets["ArmR"] = lerpf(targets["ArmR"], pitch, ik_weight)
	targets["ForeR"] = targets["ArmR"] + lerpf(old_bend, bend, ik_weight)
	line["R"] = lerpf(line["R"], yaw, ik_weight)
	arm_roll *= 1. - ik_weight


func contact_response(blocked: bool, part: RigidBody3D) -> void:
	if uses_jab():
		contact_offset = glove_offset()
	super(blocked, part)


func receive_contact(hit) -> void:
	if not hit.resolved or not uses_jab() or hit.receiver != get_node_or_null("ArmR"):
		return
	var arm: RigidBody3D = hit.receiver
	var shape := arm.shape_owner_get_owner(arm.shape_find_owner(hit.receiver_shape))
	if shape.name == &"Shoulder" and ik_weight > 0. and release_time < 0.:
		interrupted = true
		blend = 0.
		brace_upper = arm.basis
		brace_bend = (arm.basis.inverse() * get_node("ForeR").basis).get_euler().z
		brace_time_left = B.LIMB_RECOVER
		recoil()


func can_hit() -> bool:
	return not interrupted and super()
