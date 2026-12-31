# Gravity and actual contacts move the chassis. A hard fall releases
# the limbs, but only a shutdown keeps the drives off after landing.
extends RefCounted

var loose := false
var reach := 0.
var fold := 0.
var lateral := 0.


func begin(bot) -> void:
	# Classify once when balance is actually lost. Subsequent downward
	# acceleration under gravity must not cancel a working brace.
	var chest: RigidBody3D = bot.torso
	var axis: Vector3 = bot.pelvis.global_basis.y.slide(Vector3.UP).normalized()
	var outward := maxf(0., chest.linear_velocity.dot(axis))
	var down := maxf(0., -chest.linear_velocity.y)
	loose = not bot.protected_fall() or outward * outward + down * down > .26 * bot.B.GRAVITY * bot.hip_height


func resist(bot, dt: float) -> void:
	# Only intact joints transmit gearbox drag. Detached pieces have
	# already been removed from the corresponding joint collections.
	brake(bot.waist, dt)
	if is_instance_valid(bot.neck):
		brake(bot.neck, dt)
	for joint in bot.shoulders.values():
		brake(joint, dt)
	for pair in bot.leg_drives.values():
		for joint in pair:
			brake(joint, dt)
	for joint in bot.motors:
		brake(joint, dt)


func brake(joint: Joint3D, dt: float) -> void:
	var a: RigidBody3D = joint.get_node(joint.node_a)
	var b: RigidBody3D = joint.get_node(joint.node_b)
	var relative := b.angular_velocity - a.angular_velocity
	var rate := relative.length()
	if rate < .001:
		return
	var axis := relative / rate
	var inverse := axis.dot(a.get_inverse_inertia_tensor() * axis + b.get_inverse_inertia_tensor() * axis)
	if inverse <= 0.:
		return
	# Viscous drag and dry friction only oppose relative spin. Equal
	# opposite impulses preserve momentum, with no target orientation.
	var loss := minf(.44 * rate, dt * (44. * rate + 12.))
	var impulse := axis * (loss / inverse)
	a.apply_torque_impulse(impulse)
	b.apply_torque_impulse(-impulse)


func brace(bot) -> void:
	var chest: RigidBody3D = bot.torso
	var height := maxf(0., chest.global_position.y - .30)
	var down := -chest.linear_velocity.y
	var gravity: float = bot.B.GRAVITY
	var time_to_mat := (sqrt(down * down + 2. * gravity * height) - down) / gravity
	var urgent := 1. - smoothstep(.06, .24, time_to_mat)
	reach = smoothstep(0., lerpf(.115, .034, urgent), bot.phase_time)
	fold = smoothstep(.018, lerpf(.17, .08, urgent), bot.phase_time)
	lateral = clampf(-chest.global_basis.z.y, -1., 1.)
	var front := smoothstep(-.25, .35, -chest.global_basis.x.y)
	bot.targets.Torso = lerpf(-.30, -.20, front)
	bot.targets.Head = bot.targets.Torso - .25
	for side in ["L", "R"]:
		# Lead with the lower forearm on a lateral fall. The opposite
		# glove stays by the visor, leaving the planted arm room to roll.
		var lower := maxf(0., lateral * (1. if side == "R" else -1.))
		var extend := maxf(front, lower)
		var upper := lerpf(.53, 1.27, extend)
		var fore := lerpf(2.78, 2.22, extend) - .24 * lower
		if bot.working("Arm" + side):
			bot.targets["Arm" + side] = upper
			bot.targets["Fore" + side] = upper + bend(bot, "Arm" + side, "Fore" + side, fore - upper, reach)
		if bot.working("Leg" + side):
			bot.targets["Thigh" + side] = .86
			bot.targets["Shin" + side] = .86 + bend(bot, "Thigh" + side, "Shin" + side, -1.42, fold)
			bot.targets["Foot" + side] = 0.


func bend(bot, parent: String, child: String, goal: float, weight: float) -> float:
	if weight >= 1.:
		return goal
	var a: RigidBody3D = bot.get_node(parent)
	var b: RigidBody3D = bot.get_node(child)
	var actual := (a.basis.inverse() * b.basis).get_euler().z
	return lerp_angle(actual, goal, weight)


func goal(bot, joint: Generic6DOFJoint3D, actual: Basis, target: Basis) -> Basis:
	var weight := fold
	if joint == bot.waist or joint == bot.neck:
		weight = reach
	elif joint.has_meta("arm_bind"):
		var side := 1. if joint == bot.shoulders.get("R") else -1.
		target *= Basis(Vector3.RIGHT, -side * .46 * maxf(0., side * lateral))
		weight = reach
	return actual.slerp(target, weight) if weight < 1. else target


func seated(bot) -> float:
	if bot.rolling or not bot.on_back or bot.support_side() == 0:
		return 0.
	var low := 1. - smoothstep(.44, .75, bot.pelvis.position.y / bot.hip_height)
	return low * smoothstep(.15, .55, bot.brace_time)


func gather(bot) -> void:
	# A lone knee needs to fold early. Depending on the roll, the sole
	# can take weight before the remaining glove reaches the canvas.
	var load := seated(bot) * smoothstep(.24, .72, bot.brace_time)
	if load <= 0.:
		return
	var side := "R" if bot.support_side() > 0 else "L"
	var target: Dictionary = bot.targets
	target.Torso -= .23 * load
	target["Thigh" + side] = lerpf(target["Thigh" + side], .88, load)
	target["Shin" + side] = lerpf(target["Shin" + side], -1.10, load)
