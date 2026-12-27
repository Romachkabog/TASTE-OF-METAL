# Experimental right-lead controller. Only the comparison stand instantiates it.
extends "res://scripts/ActiveRig.gd"

const CLIP = preload("res://art/motion/jab.glb")
const REACH := .30
const RETURN := .40
var clip_enabled := true
var tree: AnimationTree
var skeleton: Skeleton3D
var contact_offset := Vector3.ZERO
var guard_offset := Vector3.ZERO
var ik_weight := 0.
var blend := 0.
var interrupted := false
var travel := 0.
var sample_time := 0.


func bind_clip() -> void:
	var model := CLIP.instantiate()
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
	tree.anim_player = ^"../AnimationPlayer"
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(tree)
	tree.active = true


func sample_clip(seconds: float) -> void:
	if not is_instance_valid(tree):
		bind_clip()
	sample_time = clampf(seconds, 0., REACH + RETURN)
	tree.set("parameters/phase/seek_request", sample_time)
	tree.advance(0.)


func rotation_goal(part: StringName) -> Basis:
	var i := skeleton.find_bone(part)
	var rest := skeleton.get_bone_global_rest(i).basis.orthonormalized()
	var delta := skeleton.get_bone_rest(i).basis.inverse() * Basis(skeleton.get_bone_pose_rotation(i))
	return (rest * delta * rest.inverse()).orthonormalized()


func attack_motion(dt: float) -> float:
	blend = 0.
	travel = 0.
	var before := strike_time
	if before == 0.:
		interrupted = false
	var reach := super(dt)
	if not (clip_enabled and kit and attacking and upright() and hand == "R" and hand == lead_hand
			and technique == Punch.STEP_JAB and high_target and not feint):
		return reach
	if before == 0.:
		sample_clip(0.)
		guard_offset = to_local(get_node("ForeR/Glove").global_position) - shoulder_origin()
	if interrupted or connected or yielding or brace_time_left > 0.:
		return reach
	var draw := Punch.draw(technique, true)
	var duration := kit.duration(1, 1) * Punch.duration_scale(technique, true)
	var seconds := .125 * strike_time / draw
	if strike_time > draw:
		seconds = .125 + (REACH - .125) * (strike_time - draw) / duration
	if release_time >= 0.:
		seconds = REACH + RETURN * (strike_time - release_time) / (B.JAB_RETURN + .10)
	var root := skeleton.find_bone("Pelvis")
	var last := skeleton.get_bone_pose_position(root).x
	sample_clip(seconds)
	# Root motion requests a stride. Footwork and the ground reaction own translation.
	if strike_time < draw + duration and Motion.supported(self):
		travel = clampf((skeleton.get_bone_pose_position(root).x - last) / dt, 0., .85)
	var support := 1. if Motion.supported(self) else .25
	blend = support * smoothstep(0., .065, seconds) * (1. - smoothstep(.44, .64, seconds))
	return reach


func travel_request() -> Vector2:
	var request := super()
	if blend > 0. and request.x >= 0.:
		# A fast arm can finish before the legs are ready to brake.
		var pace := minf(1., step_rate / shoulder_rates["R"])
		request.x = lerpf(request.x, travel, blend) * pace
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
	if ik_weight > 0. and joint == shoulders.get("R"):
		# Express both orientations in the moving motor frame before computing error.
		var frame: Basis = joint.get_meta("arm_bind") * relative.inverse()
		var axes := Basis.IDENTITY.slerp(frame, ik_weight)
		target = axes * target
		relative = axes * relative
	super(joint, relative, target, gain)


func shoulder_origin() -> Vector3:
	return torso.position + torso.basis * Vector3(0, .18 * kit.core_scale().y, kit.shoulder_span())


func aim(reach: float) -> void:
	super(reach)
	ik_weight = 0.
	if not clip_enabled or not attacking or not upright() or interrupted or yielding or not kit:
		return
	if hand != "R" or hand != lead_hand or technique != Punch.STEP_JAB or not high_target or feint:
		return
	if blend > 0.:
		var rear := clampf(rotation_goal("ForeL").get_euler().z, .025, 2.52)
		targets["ForeL"] = lerpf(targets["ForeL"], targets["ArmL"] + rear, blend * .34)
	var pull := strike_time - release_time if release_time >= 0. else 0.
	ik_weight = smoothstep(0., .05, strike_time) * (1. - smoothstep(.20, .33, pull))
	if not working("ArmR"):
		return
	# Two rigid links in a vertical plane. The live shoulder moves with the step.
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
	if ik_weight > 0.:
		contact_offset = to_local(get_node("ForeR/Glove").global_position) - shoulder_origin()
	super(blocked, part)


func receive_contact(hit) -> void:
	if not hit.resolved or hit.receiver != get_node_or_null("ArmR"):
		return
	var arm: RigidBody3D = hit.receiver
	var shape := arm.shape_owner_get_owner(arm.shape_find_owner(hit.receiver_shape))
	if shape.name == &"Shoulder" and blend > 0. and release_time < 0.:
		interrupted = true
		blend = 0.
		brace_upper = get_node("ArmR").basis
		brace_bend = (brace_upper.inverse() * get_node("ForeR").basis).get_euler().z
		brace_time_left = B.LIMB_RECOVER
		recoil()


func can_hit() -> bool:
	return not interrupted and super()
