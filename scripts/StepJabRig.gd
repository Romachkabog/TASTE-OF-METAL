# Step jab driven by one clip in both stances.
extends "res://scripts/ActiveRig.gd"

const Jab = preload("res://scripts/motion/JabMotion.gd")
const ClipPose = preload("res://scripts/motion/ClipPose.gd")
const Mixer = preload("res://scripts/motion/PoseMixer.gd")
const ArmIK = preload("res://scripts/motion/ArmIK.gd")
const Posture = preload("res://scripts/motion/Posture.gd")
var posture := Posture.new()
var reflected: Dictionary[StringName, Basis] = {}
var arm_ik := ArmIK.new()
var clip_enabled := true
var pose := ClipPose.new()
var mixer := Mixer.new()
var contact_offset := Vector3.ZERO
var guard_offset := Vector3.ZERO
var jab_lateral := Vector3.BACK
var ik_weight := 0.
var blend := 0.
var interrupted := false
var travel := 0.


func reset(
	use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null, plan: Stance = null
) -> void:
	mixer.clear()
	posture.reset()
	pose = ClipPose.new()
	blend = 0.
	ik_weight = 0.
	travel = 0.
	interrupted = false
	super(use_heavy, carried_hp, design, plan)


func sample_clip(seconds: float) -> void:
	if not is_instance_valid(pose.tree):
		pose.bind(self, Jab.SCENE, Jab.SKELETON, &"")
	pose.sample(seconds, seconds == 0.)


func attack_motion(dt: float) -> float:
	blend = 0.
	travel = 0.
	var before := strike_time
	if before == 0.:
		interrupted = false
	var reach := super(dt)
	if not (clip_enabled and kit and attacking and upright() and hand == lead_hand
			and technique == Punch.STEP_JAB and high_target and not feint):
		return reach
	if before == 0.:
		sample_clip(0.)
		# Use the hips at the start of the draw. Keep this axis fixed through extension.
		jab_lateral = Basis(Vector3.UP, pelvis.rotation.y).z
		guard_offset = to_local(get_node("Fore" + hand + "/Glove").global_position) - shoulder_origin()
	if interrupted or connected or yielding or brace_time_left > 0.:
		return reach
	var draw := Punch.draw(technique, true)
	var duration := kit.duration(int(hand == "R"), int(lead_hand == "R")) * Punch.duration_scale(technique, true)
	var seconds := Jab.clip_time(strike_time, draw, duration, release_time, B.JAB_RETURN + .10)
	sample_clip(seconds)
	var supported := Motion.supported(self)
	if strike_time < draw + duration and supported:
		travel = clampf(pose.root_delta.x / dt, 0., .85)
	blend = Jab.weight(seconds, supported)
	return reach


func travel_request() -> Vector2:
	var request := super()
	if blend > 0. and request.x >= 0.:
		# A fast arm can finish before the legs are ready to brake.
		var pace := minf(1., step_rate / shoulder_rates[hand])
		request.x = lerpf(request.x, travel, blend) * pace
	return request


func servo(joint: Generic6DOFJoint3D, relative: Basis, target: Basis, gain: float) -> void:
	if mixer.count > 0 and upright():
		var part := joint.node_b.get_name(joint.node_b.get_name_count() - 1)
		target = mixer.rotation(part, target)
	if ik_weight > 0. and joint == shoulders.get(hand):
		# Express both orientations in the moving motor frame before computing error.
		var frame: Basis = joint.get_meta("arm_bind") * relative.inverse()
		var axes := Basis.IDENTITY.slerp(frame, ik_weight)
		target = axes * target
		relative = axes * relative
	super(joint, relative, target, gain)


func shoulder_origin() -> Vector3:
	var span := kit.shoulder_span() * (1. if hand == "R" else -1.)
	return torso.position + torso.basis * Vector3(0, .18 * kit.core_scale().y, span)


func jab_return(pull: float) -> float:
	return smoothstep(.02, .24, pull)


func jab_offset(direction: Vector3, length: float, progress: float) -> Vector3:
	return guard_offset.lerp(direction * length, progress)


func aim(reach: float) -> void:
	super(reach)
	mixer.clear()
	ik_weight = 0.
	var free := upright() and not yielding and brace_time_left <= 0. and not (attacking and interrupted)
	posture.apply(mixer, free, blend, get_physics_process_delta_time())
	if not clip_enabled or not attacking or not upright() or interrupted or yielding or not kit:
		return
	if hand != lead_hand or technique != Punch.STEP_JAB or not high_target or feint:
		return
	if blend > 0.:
		var clip: Dictionary = pose.rotations
		if hand == "L":
			Jab.left_pose(clip, reflected)
			clip = reflected
		mixer.push(clip, Jab.UPPER if hand == "R" else Jab.LEFT_UPPER, blend)
		mixer.push(clip, Jab.LEGS if feet.swing != 0 else Jab.PLANTED, blend)
		var rear := Stance.other(hand)
		var fore := "Fore" + rear
		targets[fore] = mixer.hinge(fore, targets[fore], targets["Arm" + rear], .025, 2.52)
	var pull := strike_time - release_time if release_time >= 0. else 0.
	ik_weight = smoothstep(0., .05, strike_time) * (1. - smoothstep(.20, .33, pull))
	if not working("Arm" + hand):
		return
	# Two rigid links in a vertical plane. The live shoulder moves with the step.
	var a := B.UPPER_ARM
	var b := B.LOWER_ARM
	var direction := (punch_point - shoulder_origin()).normalized()
	var lag := maxf(0., 1. - shoulder_rates[hand])
	direction = direction.rotated(jab_lateral, B.VISOR_BIAS + .48 * lag)
	var progress := Jab.extension(pose.time)
	var offset := jab_offset(direction, a + b - .004, progress)
	if connected:
		offset = contact_offset.lerp(guard_offset, jab_return(pull))
	solve_glove(offset, ik_weight)


func solve_glove(offset: Vector3, weight: float) -> void:
	ik_weight = weight
	arm_ik.solve(pelvis.basis.inverse() * offset, B.UPPER_ARM, B.LOWER_ARM)
	var upper := "Arm" + hand
	var lower := "Fore" + hand
	var bend: float = targets[lower] - targets[upper]
	targets[upper] = lerpf(targets[upper], arm_ik.pitch, weight)
	targets[lower] = targets[upper] + lerpf(bend, arm_ik.bend, weight)
	line[hand] = lerpf(line[hand], arm_ik.yaw, weight)
	arm_roll *= 1. - weight


func contact_response(blocked: bool, part: RigidBody3D, contact_slip := 0., visor_side := 0., direction := Vector3.ZERO) -> void:
	if technique == Punch.STEP_JAB and high_target and hand == lead_hand and ik_weight > 0.:
		contact_offset = to_local(get_node("Fore" + hand + "/Glove").global_position) - shoulder_origin()
	super(blocked, part, contact_slip, visor_side, direction)


func receive_contact(hit) -> void:
	if blend <= 0. or not hit.resolved or hit.receiver != get_node_or_null("Arm" + hand):
		return
	var arm: RigidBody3D = hit.receiver
	var shape := arm.shape_owner_get_owner(arm.shape_find_owner(hit.receiver_shape))
	if shape.name == &"Shoulder" and release_time < 0.:
		interrupted = true
		posture.reset()
		ik_weight = 0.
		travel = 0.
		mixer.clear()
		blend = 0.
		brace_upper = get_node("Arm" + hand).basis
		brace_bend = (brace_upper.inverse() * get_node("Fore" + hand).basis).get_euler().z
		brace_time_left = B.LIMB_RECOVER
		recoil()


func can_hit() -> bool:
	return not interrupted and super()
