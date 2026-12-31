extends "res://scripts/MassRig.gd"

# Additional hip and upper frame rise. The same chassis drives both legs,
# including the original transfer of 10 cm below Grom's waist.
const RISE := [
	Vector2(.08, .05), Vector2(.05, .03),
	Vector2(.15, .09), Vector2(.15, .10),
	Vector2(.14, .05), Vector2(.14, .07)
]


const IMPACT_FRICTION := 1.6
var landing_motion := preload("res://scripts/motion/LandingMotion.gd").new()
var return_path := preload("res://scripts/motion/GloveRecovery.gd").new()
var strike_support := preload("res://scripts/motion/StrikeSupport.gd").new()
var released := 0.
var defense := preload("res://scripts/motion/DefenseFlow.gd").new()
var cover_level := -1.
var firm_contact := true
var limited_balance := true
var hook_entry := true
var hook_mass := 0.
var hook_level := 0.
var hook_entry_speed := 0.
var hook_unload := 0.
var hook_retreat := 0.
var hook_release := 0.
var uppercut_rise := 0.
var uppercut_edge := 0.
var rib_contact := Vector3.ZERO
var rib_fold := false
var push_kick := true
var high_chamber := true
var chamber_tuck := 0.
var pressing := false
var intercepted := false
var stopped_knee := 0.
var stopped_hip := 0.
var height_jab := true
var jab_level := 0.
var cross_guard := Vector3.ZERO
var cross_axis := Vector3.BACK
var cross_end := Vector3.ZERO
var cross_mass := 0.
var cross_brake := 0.
var cross_rise := 0.
var was_running := false
var entry_pose := {}
var entry_line := {}
var entry_flare := {}
var entry_weight := 0.


func reset(
	use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null, plan: Stance = null
) -> void:
	was_running = false
	released = 0.
	defense.reset()
	cover_level = -1.
	jab_level = 0.
	pressing = false
	entry_flare.clear()
	super(use_heavy, carried_hp, design, plan)
	if kit:
		dynamics.reaction = Dynamics.ImpactResponse.new()


func frame_rise() -> Vector2:
	return RISE[kit.models[Kit.CORE]]


func enter_round(first: bool) -> void:
	if kit:
		ringside = Ringside.new()
		if first:
			position -= basis.x * Ringside.APPROACH
			ringside.entering = true


func update_balance(dt: float) -> void:
	if dynamics.reaction and upright():
		if live:
			dynamics.reaction.support(self, dt)
		# The standing brake cannot hold a machine tipping past its boots.
		# Re-engage as the next foot catches the moving centre of mass.
		var risk := 1. - dynamics.reaction.reserve if live and limited_balance else 0.
		var amount := move_toward(released, risk, dt * (16. if risk > released else 8.))
		if amount != released:
			set_drag(amount)
	super(dt)
	if kit and (phase == Phase.DOWN or (phase == Phase.FALLING and not bracing_fall())):
		landing_motion.resist(self, dt)


func bracing_fall() -> bool:
	return protected_fall() and not landing_motion.loose


func ready_to_rise() -> bool:
	# Time since the shock, including the fall. The existing delay for
	# wear and low charge still applies after contact with the canvas.
	return super() and (not head_shock or recovery_time >= 2.)


func set_drag(amount: float) -> void:
	released = amount
	var linear := lerpf(B.LINEAR_DAMP, B.FALL_LINEAR_DAMP, amount)
	var angular := lerpf(B.FIGHT_ANGULAR_DAMP, B.FALL_ANGULAR_DAMP, amount)
	for part in bodies:
		part.linear_damp = linear
		if part == torso or part == pelvis:
			part.angular_damp = angular


func set_drives(enabled: bool) -> void:
	super(enabled)
	released = 0.
	if enabled and phase == Phase.FALLING and bracing_fall():
		# Keep the joint motors for protection without the standing drag.
		set_drag(1.)


func protect_landing() -> void:
	landing_motion.brace(self)


func crouch() -> float:
	var tuck := super()
	if phase == Phase.RISING:
		# A boot stretched in front of a seated chassis can touch the
		# canvas long before it is able to carry the remaining mass.
		tuck = maxf(tuck, landing_motion.seated(self))
	return tuck


func servo(joint: Generic6DOFJoint3D, relative: Basis, target: Basis, gain: float) -> void:
	if phase == Phase.FALLING and bracing_fall():
		target = landing_motion.goal(self, joint, relative, target)
	super(joint, relative, target, gain)


func recoil_angle() -> float:
	if dynamics.reaction and dynamics.reaction.age < INF:
		return 0.
	return super()


# Reserve the full reaction wheel for recoverable motion. A step can
# restore leverage as soon as the new sole takes load.
func balance_limit() -> float:
	if not limited_balance or not live or not kit:
		return super()
	var lean := Vector2(pelvis.basis.y.x, pelvis.basis.y.z)
	var limit := super()
	var load: float = dynamics.reaction.reserve
	var tipping := smoothstep(.18, .38, lean.length())
	if tipping <= 0.:
		return limit * load
	var reserve := 0.
	if support.size():
		var direction := lean.normalized()
		var margin := -INF
		for point in support:
			margin = maxf(margin, (point - capture).dot(direction))
		reserve = smoothstep(-.30, .0, margin)
	return limit * minf(load, lerpf(1., reserve, tipping))


func brace_contact(part: RigidBody3D) -> void:
	super(part)
	# Only the temporary rough material created by brace_contact. Keep
	# the usual brake duration, release and landing material.
	if not firm_contact or braced_part != part or grip_left <= 0.:
		return
	if part.name.begins_with("Fore") or (technique == Punch.KICK and part.name.begins_with("Foot")):
		part.physics_material_override.friction = IMPACT_FRICTION


# Ropes and the opponent can touch a boot during recovery. Keep the
# collision response, but only a working leg on the mat grants support.
func foot_down(foot: RigidBody3D) -> bool:
	return super(foot) and floor_contact(foot)


func hand_planted(side: String) -> bool:
	return working("Arm" + side) and floor_contact(get_node("Fore" + side))


func step_contact(foot: RigidBody3D) -> bool:
	return foot_down(foot)


func can_kick() -> bool:
	return super() and foot_down(rear_foot)


# A head knockdown skips aim() while the motors are off. Discard the
# transition immediately, even when there won't be another pose this tick.
func reset_drive() -> void:
	super()
	strike_support.unload = 0.
	return_path.clear()
	rib_fold = false
	chamber_tuck = 0.
	pressing = false
	intercepted = false
	entry_weight = 0.
	entry_pose.clear()
	entry_line.clear()


func change_phase(next: Phase) -> void:
	if next == Phase.FALLING:
		landing_motion.begin(self)
		was_running = false
		defense.reset()
		if dynamics.reaction:
			dynamics.reaction.reset()
		entry_flare.clear()
	super(next)


# Align the glove during the draw, then drive it along the committed
# line as the hip turns. The high lead jab keeps its own motion.
func guided_straight() -> bool:
	if not kit or not attacking or low_target or feint or not upright() or yielding or not working("Arm" + hand):
		return false
	if technique == Punch.RETREAT:
		return true
	return technique in [Punch.STRAIGHT, Punch.STEP_JAB] and (hand != lead_hand or not high_target)


func head_hook() -> bool:
	return kit != null and attacking and technique == Punch.HOOK and high_target and not low_target \
			and not feint and upright() and not yielding and working("Arm" + hand)


func hook_pose(reach: float) -> void:
	var draw := smoothstep(0., Punch.draw(technique, hand == lead_hand), strike_time)
	var sweep := smoothstep(.18, .95, reach)
	var side := 1. if hand == "R" else -1.
	var heavy := hook_mass
	# Keep the descending arc when punching down. On a level line,
	# lift the elbow before opening the forearm and turning inward.
	var level := smoothstep(-.26, -.10, hook_level)
	var rise := smoothstep(.10, .30, hook_level)
	var rear := hand != lead_hand
	var entry := smoothstep(.10, .45, hook_entry_speed)
	var compensation := .16 if rear else .14
	var lift := .25 * draw * (1. - sweep) + (.05 + compensation * heavy - .16 * rise) * sweep
	# The rear elbow travels farther. Clear the opposing forearm before
	# turning in, while the nearer lead arm can stay folded on entry.
	if rear:
		lift += .16 * entry * draw * (1. - sweep)
	targets["Arm" + hand] += lift * level
	var opening := .25 + (.19 * heavy + .02 * entry if rear else -.10 * entry)
	if rear:
		# Keep the elbow up and unfold the forearm toward the retreating visor.
		targets["Arm" + hand] += .09 * hook_retreat * sweep * level
		opening += .24 * hook_retreat
	targets["Fore" + hand] += (lift - opening * sweep) * level
	var turn := lerpf(.425, .24, rise) - .18 * hook_retreat if rear else .24
	line[hand] += side * lerpf(turn, .46, heavy) * sweep * level


# Release the striking shoulder before folding the elbow. Otherwise a
# trapped glove can lever the lighter chassis off its front foot.
func arm_recovery() -> float:
	return minf(lerpf(1., .07, strike_support.unload), recovery_power())


func recovery_power() -> float:
	if attacking and connected and release_time >= 0. and technique == Punch.UPPERCUT and high_target and hand != lead_hand:
		var brake := lerpf(.20, .35, uppercut_edge)
		return lerpf(brake, 1., smoothstep(.08, .22, strike_time - release_time))
	if connected and release_time >= 0. and head_hook():
		# Keep braking torque on a heavy glove while it is in contact.
		var resistance := .60 if outcome == Outcome.BLOCKED else .95
		var brake := lerpf(lerpf(.08, resistance, hook_release), 1., hook_mass)
		brake = lerpf(brake, minf(brake, .16), hook_unload)
		return lerpf(brake, 1., smoothstep(.10, .24, strike_time - release_time))
	return super.arm_recovery()


func folding_hook() -> bool:
	return release_time >= 0. and head_hook() and strike_time - release_time >= hook_hold()


func hook_hold() -> float:
	return .13 * hook_mass * (1. - hook_unload)


# A heavy rear hook can leave the lead boot hanging while the pelvis
# rises over the back toe. Open the free knee as the weight comes back.
# Keep both link lengths and leave the loaded leg and the gait alone.
func catch_hook() -> void:
	if hand == lead_hand or feet.swing != 0 or hook_mass <= 0. or not mobile():
		return
	var pull := strike_time - release_time
	var rise := clampf(pelvis.position.y - hip_height - B.ANKLE_Y, 0., .045)
	var reach := rise * hook_mass * smoothstep(.01, .12, pull) * (1. - smoothstep(.21, .33, pull))
	if reach <= 0.:
		return
	var thigh := "Thigh" + lead_hand
	var shin := "Shin" + lead_hand
	var bend: float = (targets[thigh] - targets[shin]) * .5
	var open := bend - acos(clampf(cos(bend) + reach / (2. * leg_segment), 0., cos(.17)))
	targets[thigh] -= maxf(0., open)
	targets[shin] += maxf(0., open)


func hook_return() -> void:
	var pull := strike_time - release_time
	var fold := pull - hook_hold()
	var hold := 1. - smoothstep(.24, .39, pull)
	var start := .055 * (1. - hook_mass) * (1. - hook_release)
	var finish := .095 if outcome == Outcome.BLOCKED else .065
	# After reaching to meet a retreat, clear the visor before the
	# shoulder carries the rear glove across it. Keep the block softer.
	if hand != lead_hand:
		finish = .060 if outcome == Outcome.BLOCKED else .040
	var retract := smoothstep(start, lerpf(lerpf(.185, finish, hook_release), .10, hook_mass), fold)
	# A wide chassis needs a steeper inward angle to cover the visor.
	var broad := smoothstep(.32, .345, kit.shoulder_span())
	var cover := Vector3(1.19, 3.07, lerpf(.25, .39, broad))
	for side in [hand, Stance.other(hand)]:
		if not working("Arm" + side):
			continue
		var weight := hold * (retract if side == hand else smoothstep(0., .09, fold))
		targets["Arm" + side] = lerpf(targets["Arm" + side], cover.x, weight)
		targets["Fore" + side] = lerpf(targets["Fore" + side], cover.y, weight)
		line[side] = lerpf(line[side], cover.z * (1. if side == "R" else -1.), weight)
		if side == hand:
			arm_roll *= 1. - weight


# Sample separation only during normal target tracking. The arc stays
# committed even if the defender changes direction after the draw.
func strike_target(draw: float, duration: float, tempo: float) -> Vector3:
	if head_hook() and hand != lead_hand:
		var foe := punch_node.get_parent()
		if foe.has_method("chassis_velocity"):
			var axis := pelvis.global_basis.x.slide(Vector3.UP).normalized()
			var speed: float = (foe.chassis_velocity() - chassis_velocity()).dot(axis)
			var gap: float = (foe.pelvis.global_position - pelvis.global_position).dot(axis)
			var closing := smoothstep(0., .14, hook_entry_speed)
			var far := smoothstep(1., B.ATTACK_DISTANCE, gap) * smoothstep(.0, .09, speed)
			hook_retreat = maxf(smoothstep(.08, .23, speed) * closing, .45 * far)
	return super(draw, duration, tempo)


func lead_horizon(lateral_speed: float) -> float:
	# A target crossing away from the rear shoulder needs more lead.
	# On the glove side the target already steps into the punching lane.
	if high_target and guided_straight():
		var away := lateral_speed if hand == "L" else -lateral_speed
		return lerpf(super(lateral_speed), .21, smoothstep(0., .18, away))
	return super(lateral_speed)


func attack_motion(dt: float) -> float:
	if strike_time == 0. and technique == Punch.UPPERCUT:
		uppercut_edge = 0.
		uppercut_rise = 0.
		if high_target and is_instance_valid(punch_node):
			uppercut_rise = smoothstep(.08, .32, punch_node.global_position.y - get_node("Head").global_position.y)
	if strike_time == 0. and head_hook():
		hook_retreat = 0.
		hook_release = 0.
		hook_unload = 0.
		hook_mass = smoothstep(4.5, 8., kit.kg(Kit.FIST_R if hand == "R" else Kit.FIST_L))
		hook_level = 0.
		if is_instance_valid(punch_node):
			hook_level = punch_node.global_position.y - get_node("Head").global_position.y
		hook_entry_speed = chassis_velocity().dot(pelvis.global_basis.x.slide(Vector3.UP).normalized())
	if strike_time == 0. and guided_straight():
		cross_guard = to_local(get_node("Fore" + hand + "/Glove").global_position) - shoulder_origin()
		cross_axis = Basis(Vector3.UP, pelvis.rotation.y).z
		# A moving chassis can carry the fist past the contact. Start
		# unloading earlier without stacking the two corrections.
		var forward := pelvis.global_basis.x.slide(Vector3.UP).normalized()
		var entry := 0. if high_target else smoothstep(.10, .45, chassis_velocity().dot(forward))
		cross_mass = smoothstep(4.5, 8., kit.kg(Kit.FIST_R if hand == "R" else Kit.FIST_L))
		cross_brake = maxf(cross_mass, entry)
		# Keep the normal knee load when reaching up. Raise the line of
		# the rear glove only during a prepared level change.
		cross_rise = maxf(0., -dynamics.level_gap) if not high_target and dynamics.level_change > 0. else 0.
	return super(dt)


# Advance both the brace release and the glove return by up to 10 ms.
# The same clock keeps the shoulder from pushing against the retreating fist.
func cross_release_clock() -> float:
	return strike_time - release_time + .010 * cross_brake


func cross_pose() -> void:
	var length := B.UPPER_ARM + B.LOWER_ARM - .005
	var aim_line := (punch_point - shoulder_origin()).normalized()
	var lag := maxf(0., 1. - shoulder_rates[hand])
	var head_gap: float = punch_point.y - get_node("Head").position.y if high_target else 0.
	var rise := smoothstep(.08, .35, head_gap)
	var pitch := .20 + .48 * lag + .12 * rise if high_target else -.12 + .19 * cross_rise
	if technique == Punch.RETREAT and high_target:
		# Keep the wrist below the top of the visor as the hips move away.
		pitch -= .15 * rise
	var finish := aim_line.rotated(cross_axis, pitch) * length
	var draw := smoothstep(0., Punch.draw(technique, hand == lead_hand), strike_time)
	var ready := cross_guard
	if high_target:
		ready.y = lerpf(ready.y, finish.y, .80 * draw) + .09 * rise * draw
	else:
		ready.y = lerpf(ready.y, finish.y, draw)
	# Set the body line during the draw so the elbow need not sweep
	# across the target at contact. A heavy glove needs a longer lead.
	var alignment := .5 + .10 * cross_mass if high_target else .82 + .12 * cross_mass
	if high_target:
		# Line up a descending cross before extension. Leave some room
		# for hip rotation so the glove does not clip the visor edge.
		var drop := smoothstep(.10, .30, -head_gap)
		alignment = lerpf(alignment, .74, drop)
	ready += cross_axis * (finish - ready).dot(cross_axis) * alignment * draw
	if technique == Punch.RETREAT:
		# Tuck the elbow and bring the striking glove up beside the chin.
		# The strike then uses the full extension curve at normal speed.
		var side := 1. if hand == "R" else -1.
		var chamber := pelvis.basis * Vector3(.30, .14, -.10 * side)
		ready = cross_guard.lerp(chamber, smoothstep(.045, .32, strike_time))
	var goal := ready.lerp(finish, extension)
	var pull := strike_time - release_time if release_time >= 0. else 0.
	if release_time >= 0.:
		if high_target:
			# Fold the elbow before lowering the glove. Keep the return
			# relative to the moving shoulder, even if the opponent slips.
			var cover := cross_guard
			cover.y = maxf(cover.y, get_node("Head").position.y - shoulder_origin().y - .045)
			cover += cross_axis * (cross_end - cover).dot(cross_axis) * .32
			goal = cross_end.lerp(cover, smoothstep(.018, .18, pull))
			goal = goal.lerp(cross_guard, smoothstep(.19, .32, pull))
		else:
			goal = cross_end.lerp(cross_guard, smoothstep(.025, .24, pull))
		if connected and outcome == Outcome.LANDED:
			var unload := smoothstep(.015, .085 - .025 * cross_brake, cross_release_clock()) * (1. - smoothstep(.085, .20, pull))
			var retract := (.10 + .08 * cross_brake) * unload
			if not high_target:
				# Keep the elbow folded as the torso follows through.
				var fold := smoothstep(.043, .115, pull) * (1. - smoothstep(.18, .27, pull))
				retract += .17 * cross_brake * fold
			goal -= cross_end.normalized() * retract
	else:
		cross_end = goal
	var weight := smoothstep(0., .06, strike_time) * (1. - smoothstep(.18, .32, pull))
	solve_glove(goal, weight)


func retreat_setup() -> float:
	return .50 - Punch.draw(Punch.RETREAT, true) if kit else 0.


# Cover the jaw before the arm extends. Let the chest follow the
# backwards step only after the punch, including a miss or a block.
func retreat_pose() -> void:
	var pull := strike_time - release_time if release_time >= 0. else 0.
	var cover := smoothstep(.015, .255, strike_time) * (1. - smoothstep(.16, .32, pull))
	var lean := smoothstep(.0, .11, pull) * (1. - smoothstep(.13, .31, pull))
	targets.Torso += .115 * lean
	targets.Head -= .055 * cover
	var other := Stance.other(hand)
	if working("Arm" + other):
		var side := 1. if other == "R" else -1.
		targets["Arm" + other] = lerpf(targets["Arm" + other], 1.04, cover)
		targets["Fore" + other] = lerpf(targets["Fore" + other], 3.06, cover)
		line[other] = lerpf(line[other], side * .34, cover)


# A taller chest gives the fist more room to rise without a deep dip.
func tall_chest() -> float:
	return smoothstep(1.12, 1.20, kit.core_scale().y) if kit else 0.


# Open the knees with the rising glove. Freeze the drive at release
# so folding the arm cannot start another dip.
func uppercut_load() -> float:
	if low_target or feint:
		return super()
	var draw := smoothstep(0., Punch.draw(technique, hand == lead_hand), strike_time)
	var drive := release_reach if release_time >= 0. else extension
	var depth := .45
	if not high_target:
		# The rear shoulder already has a longer path to build momentum.
		depth = lerpf(.60, .30 if hand == lead_hand else .25, tall_chest())
	var load := depth * draw * (1. - smoothstep(0., .80, drive))
	if release_time >= 0.:
		load *= 1. - smoothstep(0., .14, strike_time - release_time)
	return load


# Only carry the last running command into the draw. The attack clock
# already tracks shoulder inertia, wear and available power.
func aim(reach: float) -> void:
	strike_support.advance(self, get_physics_process_delta_time())
	if guarding and upright() and not yielding:
		var goal := 1. if high_guard else 0.
		cover_level = goal if cover_level < 0. else move_toward(
			cover_level, goal, get_physics_process_delta_time() / .15)
	else:
		cover_level = -1.
	var drawing := hook_entry and attacking and technique == Punch.HOOK and upright() \
			and not yielding and stagger <= 0. and release_time < 0. and not feint
	if drawing and was_running:
		entry_pose = targets.duplicate()
		entry_line = line.duplicate()
	elif not drawing:
		entry_pose.clear()
	was_running = running and not attacking and upright() and not yielding and stagger <= 0.
	entry_weight = 0.
	if not entry_pose.is_empty():
		entry_weight = 1. - smoothstep(0., .135, strike_time)
		if entry_weight <= 0.:
			entry_pose.clear()
	super(reach)
	if phase == Phase.RISING:
		landing_motion.gather(self)
	if guided_straight():
		cross_pose()
		if technique == Punch.RETREAT:
			retreat_pose()
	elif attacking and technique == Punch.UPPERCUT and not high_target and not low_target and kit != null \
			and not feint and upright() and not yielding and working("Arm" + hand) and release_time < 0.:
		var draw := smoothstep(0., Punch.draw(technique, hand == lead_hand), strike_time)
		# Align during the draw and unwind before full extension.
		var tuck := draw * (1. - smoothstep(.08, .95, extension))
		line[hand] += (.22 if hand == "R" else -.22) * tuck
		targets["Arm" + hand] -= .16 * tuck
		targets["Fore" + hand] -= lerpf(.20, .10, tall_chest()) * tuck
	elif attacking and connected and technique == Punch.UPPERCUT and not high_target and not low_target \
			and release_time >= 0. and outcome == Outcome.LANDED and upright() and not yielding \
			and working("Arm" + hand) and is_instance_valid(punch_node):
		# The knees can already be lifting while the glove is pinned
		# against the ribs. Draw the elbow back before raising the guard.
		var pull := strike_time - release_time
		if not rib_fold and pull >= .036 and pull < .055:
			rib_fold = strike_support.touches(get_node("Fore" + hand), punch_node)
		if rib_fold:
			var fold := smoothstep(.03, .065, pull) * (1. - smoothstep(.125, .24, pull))
			var arm := rib_contact - shoulder_origin()
			solve_glove(arm.limit_length(.39), fold)
	elif attacking and technique == Punch.UPPERCUT and high_target and not feint and upright() \
			and not yielding and working("Arm" + hand):
		# Keep the glove close until it clears the chest. Open the elbow
		# before lowering the upper arm, then blend out from the hit pose.
		var lead := hand == lead_hand
		var lift := uppercut_rise * smoothstep(0., .20, strike_time)
		var drive := extension if release_time < 0. else release_reach
		if release_time >= 0.:
			lift *= 1. - smoothstep(0., .15, strike_time - release_time)
		targets["Arm" + hand] += lift * (1.08 - (.73 if lead else .75) * smoothstep(.50, 1., drive))
		targets["Fore" + hand] += lift * (1.00 - (1.10 if lead else 1.06) * smoothstep(.30, 1., drive))
		# Finish turning the rear shoulder before the last part of the
		# rising arc so the glove does not sweep across the visor.
		var turn := smoothstep(.16, .32 if lead else .28, strike_time)
		line[hand] += (1. if hand == "R" else -1.) * lift * lerpf(.18, .39 if lead else .42, turn)
		var tuck := .25 if lead else .14
		line[hand] += (tuck if hand == "R" else -tuck) * uppercut_load()
		if connected and hand != lead_hand and release_time >= 0.:
			var pull := strike_time - release_time
			var fold := smoothstep(.015, lerpf(.105, .045, uppercut_edge), pull) * (1. - smoothstep(.105, .27, pull))
			targets["Arm" + hand] -= .40 * fold
			targets["Fore" + hand] += .35 * fold
	elif head_hook():
		if release_time < 0.:
			hook_pose(reach)
		else:
			if connected:
				catch_hook()
			if folding_hook():
				hook_return()
	return_path.apply(self)
	if push_kick and kicking and technique == Punch.KICK and upright() and not yielding:
		push_pose()
	else:
		pressing = false


func spread_drive() -> bool:
	return firm_contact


func contact_response(blocked: bool, part: RigidBody3D, contact_slip := 0., visor_side := 0., direction := Vector3.ZERO) -> void:
	if technique in [Punch.STEP_JAB, Punch.RETREAT]:
		return_path.capture(self, direction)
	if technique == Punch.UPPERCUT and not high_target and not low_target:
		rib_contact = to_local(get_node("Fore" + hand + "/Glove").global_position)
	if head_hook() and not blocked:
		# A rising chassis must not hang from a heavy glove caught under
		# the visor. Release the shoulder while the elbow folds to guard.
		hook_unload = hook_mass * smoothstep(.05, .34, pelvis.linear_velocity.y)
	if head_hook() and hand != lead_hand:
		# Brake the forward step against a guard. On a clean hit release the elbow
		# sooner only when the hook was extended to meet a retreating visor.
		hook_release = smoothstep(.02, .12, hook_entry_speed) if blocked else smoothstep(.05, .32, hook_retreat)
	if guided_straight():
		# A fast glancing contact can drag the glove back across the target
		# as the elbow folds. Unload along the actual arm line first.
		if not blocked:
			cross_brake = maxf(cross_brake, smoothstep(.6, 1.6, contact_slip))
		cross_end = to_local(get_node("Fore" + hand + "/Glove").global_position) - shoulder_origin()
	elif technique == Punch.UPPERCUT and high_target and not blocked:
		# Fold sooner on a sloped side plate, but keep the normal return
		# when the glove meets the flat front of the visor.
		uppercut_edge = uppercut_rise * smoothstep(.20, .65, visor_side)
	super(blocked, part, contact_slip, visor_side, direction)
	var is_push := push_kick and kicking and technique == Punch.KICK
	pressing = is_push and not blocked and can_press(part) and boot_supported(part)
	intercepted = is_push and not pressing
	if intercepted:
		stopped_knee = brace_bend
		stopped_hip = (pelvis.basis.inverse() * brace_upper).get_euler().z


func can_press(boot: RigidBody3D) -> bool:
	return attacking and upright() and not yielding and stagger <= 0. \
			and strike_time - release_time <= .19 and is_instance_valid(punch_node) \
			and working("Leg" + hand) and boot == get_node("Foot" + hand) \
			and foot_down(rear_foot if hand == "R" else forward_foot)


func maintaining_pressure(boot: RigidBody3D) -> bool:
	return pressing and can_press(boot)


# Jolt owns the contact. Once the sole slips off, a later touch cannot restart the push.
func boot_supported(boot: RigidBody3D) -> bool:
	var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i) as RigidBody3D
		if other and other.get_parent() == punch_node.get_parent() and other.name in [&"Torso", &"Pelvis"]:
			return true
	return false


func kick_duration() -> float:
	return .28 if push_kick and technique == Punch.KICK else super()


func push_pose() -> void:
	var shin := "Shin" + hand
	var thigh := "Thigh" + hand
	if high_chamber and strike_time < .145 and is_instance_valid(punch_node):
		var foe := punch_node.get_parent()
		if foe and foe.has_method("chassis_velocity"):
			var axis := pelvis.global_basis.x.slide(Vector3.UP).normalized()
			var closing: float = (chassis_velocity() - foe.chassis_velocity()).dot(axis)
			var gap: float = (foe.pelvis.global_position - pelvis.global_position).dot(axis)
			var near := 1. - smoothstep(.91, 1.04, gap - clampf(closing, 0., 1.5) * .14)
			chamber_tuck = move_toward(chamber_tuck, near, get_physics_process_delta_time() * 14.)
	targets[shin] -= .16 * kick_lift() * (1. - extension)
	targets[thigh] += .16 * extension * kick_lift()
	# Raise both links together to preserve the knee bend. Shorter links
	# need more rotation, especially when reaching up to a higher chassis.
	var angle := lerpf(.40, .38, smoothstep(.53, .56, leg_segment))
	angle += .04 * smoothstep(.045, .095, punch_point.y - torso.position.y)
	var raise := angle * kick_lift() * (1. - .40 * extension) if high_chamber else 0.
	if release_time >= 0.:
		raise *= 1. - smoothstep(.08, .23, strike_time - release_time)
	targets[thigh] += raise
	targets[shin] += raise
	if chamber_tuck > 0. and release_time < 0.:
		var fold := smoothstep(.008, .11, strike_time) * (1. - smoothstep(.15, .29, strike_time))
		targets[shin] = maxf(targets[thigh] - 1.99, targets[shin] - .72 * chamber_tuck * fold)
	if intercepted:
		# A forearm or thigh stopped the sole. Clear the plate with the
		# heel tucked before lowering the leg, or the boot can lever the
		# entire chassis up as the knee straightens on the way down.
		var pull := strike_time - release_time
		var tuck := smoothstep(.015, .18, pull)
		targets[thigh] = minf(targets[thigh], stopped_hip - .32 * tuck)
		brace_bend = lerpf(stopped_knee, minf(stopped_knee, -1.96), smoothstep(.0, .13, pull))
		var limit: float = targets[thigh] + brace_bend
		targets[shin] = lerpf(minf(targets[shin], limit), targets[shin], smoothstep(.34, .50, pull))
	if not pressing:
		return
	var elapsed := strike_time - release_time
	var boot: RigidBody3D = get_node("Foot" + hand)
	if not can_press(boot) or not boot_supported(boot):
		pressing = false
		return
	# Only change motor targets. No second hit or impulse is applied.
	var press := smoothstep(.01, .13, elapsed) * (1. - smoothstep(.16, .19, elapsed))
	targets[thigh] = lerpf(targets[thigh], 2.03, press)
	targets[shin] = lerpf(targets[shin], 1.86, press)


func drive_waist(reach: float) -> void:
	if entry_weight > 0.:
		for id in ["Torso", "Head"]:
			targets[id] = lerpf(targets[id], entry_pose[id], entry_weight)
		for side in ["R", "L"]:
			if not working("Arm" + side):
				continue
			for id in ["Arm" + side, "Fore" + side]:
				targets[id] = lerpf(targets[id], entry_pose[id], entry_weight)
			line[side] = lerpf(line[side], entry_line[side], entry_weight)
		arm_roll *= 1. - entry_weight
	defense.advance(self, get_physics_process_delta_time())
	super(reach)


func shoulder_flare(side: String) -> float:
	if entry_weight > 0. and working("Arm" + side):
		return entry_flare.get(side, 0.) * entry_weight
	var angle := super(side)
	if was_running:
		entry_flare[side] = angle
	return angle


func steady_arms() -> bool:
	return entry_weight > 0. or (connected and folding_hook()) or super()


# Lift the glove during the draw so a short striker clears the chest
# before extension. Only use the target sampled by the normal jab clock.
func jab_offset(direction: Vector3, length: float, progress: float) -> Vector3:
	var offset := super(direction, length, progress)
	if not height_jab:
		return offset
	if strike_time <= .100:
		jab_level = clampf(punch_point.y - get_node("Head").position.y, -.45, .45)
	var lift := smoothstep(.025, .16, pose.time) * (1. - smoothstep(.31, .55, pose.time))
	lift *= smoothstep(.025, .14, absf(jab_level))
	offset.y += jab_level * (.35 if jab_level > 0. else .22) * lift * (1. - .45 * progress)
	# Bring the elbow in early, then open the line as the chest turns.
	offset += jab_lateral * (1. if hand == "R" else -1.) * lerpf(-.06 if jab_level > 0. else -.08, .055, progress) * lift
	return offset.limit_length(length)


# A downward jab can peel off sooner. Allow more settling time when
# reaching up. Preserve the existing hold on blocks and at equal height.
func jab_release_weight() -> float:
	if not height_jab or outcome != Outcome.LANDED:
		return 0.
	return smoothstep(.025, .14, absf(jab_level))


func brace_weight() -> float:
	var hold := super() * return_path.brace(self)
	if rib_fold:
		hold *= 1. - smoothstep(.030, .054, strike_time - release_time)
	if connected and technique == Punch.UPPERCUT and high_target and hand != lead_hand and outcome == Outcome.LANDED:
		hold *= 1. - smoothstep(.012, .060, strike_time - release_time)
	if connected and head_hook():
		var pull := strike_time - release_time
		var level := 1. - smoothstep(.10, .26, absf(hook_level))
		var normal := level * smoothstep(.012, .060, pull) if outcome == Outcome.LANDED else 0.
		var early := smoothstep(0., .040 if outcome == Outcome.BLOCKED else .025, pull)
		hold *= 1. - lerpf(normal, early, hook_release)
	if connected and guided_straight() and outcome == Outcome.LANDED:
		hold *= 1. - smoothstep(.015, .080 - .035 * cross_brake, cross_release_clock())
	if pressing:
		hold *= 1. - smoothstep(.008, .065, strike_time - release_time)
	if connected and technique == Punch.STEP_JAB and hand == lead_hand and high_target and ik_weight > 0.:
		var pull := strike_time - release_time
		var ease := smoothstep(.018, .075, pull) if jab_level > 0. else smoothstep(.008, .053, pull)
		hold *= 1. - ease * jab_release_weight()
	return hold


func jab_return(pull: float) -> float:
	# Keep the normal recovery arc when reaching up. A fast pull here
	# drags the glove down the visor before the elbow clears it.
	if jab_level >= 0.:
		return super(pull)
	return lerpf(super(pull), smoothstep(.008, .14, pull), jab_release_weight())


# Bring the forearms across the abdomen. Broader shoulders need a
# tighter line and lower wrists to meet a rising boot between the elbows.
func low_cover(broad: float, _lead: bool) -> Vector3:
	return Vector3(.42, 1.48, .59).lerp(Vector3(.42, 1.18, .82), broad)


func guard_pose(broad: float, lead: bool) -> Vector3:
	if cover_level <= 0. or cover_level >= 1.:
		return super(broad, lead)
	return low_cover(broad, lead).lerp(high_cover(broad, lead), smoothstep(0., 1., cover_level))


func step_lane(side: float) -> bool:
	return feet.swing == 0 and feet.offset.is_zero_approx() \
			and foot_down(rear_foot if side > 0. else forward_foot) \
			and Motion.space(self, Vector2(-.80, side).normalized())


func slip_side(foe) -> float:
	if foe.high_target:
		return super(foe)
	if foe.low_target or foe.technique not in [Punch.STRAIGHT, Punch.STEP_JAB, Punch.KICK]:
		return 0.
	var side := 1. if foe.hand == "R" else -1.
	if step_lane(side):
		return side
	return -side if step_lane(-side) else 0.


# Estimate the line once at decision time. Do not feed this prediction
# back into punch_point once the shoulder has committed.
func counter_line(foe, distance: float) -> Vector2:
	var gap: Vector3 = (foe.torso.global_position - pelvis.global_position).slide(Vector3.UP)
	var velocity: Vector3 = (foe.pelvis.linear_velocity - pelvis.linear_velocity).slide(Vector3.UP)
	var travel := (velocity * .15).limit_length(.16)
	return Vector2(distance + travel.dot(gap.normalized()), (gap + travel).dot(pelvis.global_basis.z))


func counter_obstacle(foe, distance: float) -> String:
	if not live:
		return ""
	if foe.can_hit() or foe.counter_window <= 0.:
		return "Для ответа дождитесь окончания опасной фазы удара."
	if evading or yielding or not (foot_down(forward_foot) or foot_down(rear_foot)):
		return "Для ответа нужно закончить уклон и опереться на ринг."
	var lane := counter_line(foe, distance)
	if absf(lane.y) > .32:
		return "Нужно довернуться к сопернику."
	if lane.x > B.ATTACK_DISTANCE + .045:
		return "Соперник выходит из зоны ответа."
	return ""


func evade(side: float, compact := false) -> void:
	if evading:
		return
	super(side)
	if evading:
		feet.dodge_step = not compact and step_lane(feet.dodge_side)


func drive_legs() -> void:
	strike_support.cushion(self)
	# One toe-off after loading the opposite leg. A missed window cannot
	# turn into a delayed launch on the closing step.
	if evading and feet.dodge_step and not feet.dodge_launched and feet.phase > .11 \
			and feet.swing == int(feet.dodge_side):
		feet.dodge_launched = true
		var axis := Vector2(-.80, feet.dodge_side).normalized()
		var support_foot := rear_foot if feet.dodge_side > 0. else forward_foot
		if live and upright() and mobile() and not attacking and not yielding and stagger <= 0. \
				and foot_down(support_foot) and Motion.space(self, axis):
			Motion.push(self, axis, 1.40 * step_rate * support_reserve(), 0., true)
	super()
