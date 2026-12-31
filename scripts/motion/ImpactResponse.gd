# The solver owns momentum. This layer gives the joints room to follow a
# collision and requests a step when the measured capture point leaves a sole.
extends RefCounted

var angle := Vector3.ZERO
var speed := Vector3.ZERO
var neck := Vector2.ZERO
var neck_rate := Vector2.ZERO
var travel := Vector2.ZERO
var zone := &""
var age := INF
var sink := 0.
var sink_speed := 0.
var reserve := 1.
var stagger := Vector2.ZERO
var stepped := false
var boot: RigidBody3D
var contact_tick := -1


func reset() -> void:
	angle = Vector3.ZERO
	speed = Vector3.ZERO
	neck = Vector2.ZERO
	neck_rate = Vector2.ZERO
	travel = Vector2.ZERO
	zone = &""
	age = INF
	sink = 0.
	sink_speed = 0.
	reserve = 1.
	stagger = Vector2.ZERO
	stepped = false
	boot = null


func receive(bot, hit, crash := false) -> void:
	if hit.push_vector.is_zero_approx() and hit.turn_vector.is_zero_approx():
		return
	# Blend impacts during a combination, but don't keep stepping along
	# an old line when the rival has changed sides.
	travel *= exp(-age / .12)
	age = 0.
	zone = hit.zone
	stepped = false
	# Being pressed against a post doesn't end the boot contact.
	if not crash:
		boot = null
		contact_tick = Engine.get_physics_frames()
		if hit.kick and hit.zone == &"Torso" and is_instance_valid(hit.source):
			var owner: Node = hit.source.get_parent()
			if owner.has_method("maintaining_pressure") and owner.maintaining_pressure(hit.source):
				boot = hit.source
	# A glove already protected by the guard has its own independent return.
	var head: bool = hit.zone == &"Head"
	var scale := 1. if head or hit.zone == &"Torso" else (.24 if hit.blocked else .48)
	feed(bot, hit.push_vector, hit.turn_vector, scale, head)
	if (head or hit.zone == &"Torso") and not crash and not hit.kick and bot.stance_loaded() and bot.feet.swing == 0:
		# Anticipate a sharp blow with the familiar boxing step before
		# the filtered centre velocity catches up with the solver.
		var delta: Vector3 = bot.pelvis.global_basis.inverse() * hit.push_vector / bot.total_mass
		var planar := Vector2(delta.x, delta.z)
		if planar.length() > .30 and planar.normalized().x < -.80:
			bot.dynamics.step = planar.normalized() * lerpf(.68, .93, smoothstep(.30, .68, planar.length()))
			bot.dynamics.step_time = .23
			stepped = true


func feed(bot, impulse: Vector3, moment: Vector3, scale: float, head: bool) -> void:
	var local: Basis = bot.pelvis.global_basis.inverse()
	var height := maxf(.5, bot.hip_height)
	var reference := maxf(bot.total_mass, 1.) * sqrt(bot.B.GRAVITY * height)
	var velocity: Vector3 = local * impulse / reference
	var lever: Vector3 = local * moment / (reference * height)
	var axis: Vector3 = bot.global_basis.inverse() * impulse
	travel += Vector2(axis.x, axis.z) / maxf(bot.total_mass, 1.)
	var downward := maxf(0., -velocity.y)
	sink_speed = minf(1.6, sink_speed + (velocity.length() + downward) * scale * 6.)
	# An eccentric contact turns the chassis about the waist. The visor
	# lags a chest hit, but leads the motion when struck directly.
	var spring := lerpf(29., 21., bot.motion_weight())
	var bend := lever * Vector3(2.1, 3.2, 2.1) * scale
	speed = (speed + bend * (exp(1.) * spring)).limit_length(12.)
	var visor := Vector2(lever.y, -velocity.x) * (1.45 if head else -.36) * scale
	neck_rate = (neck_rate + visor * (exp(1.) * spring)).limit_length(12.)


# Read only the loaded part of a push. There is no second score, damage,
# application of force or restart of the initial stagger clock here.
func read_pressure(bot) -> void:
	if not is_instance_valid(boot) or Engine.get_physics_frames() == contact_tick:
		return
	contact_tick = Engine.get_physics_frames()
	var striker = boot.get_parent()
	if not striker.maintaining_pressure(boot):
		boot = null
		return
	var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
	var push := Vector3.ZERO
	var turn := Vector3.ZERO
	var touching := false
	for i in state.get_contact_count():
		var part := state.get_contact_collider_object(i)
		if part != bot.torso and part != bot.pelvis:
			continue
		touching = true
		var normal := state.get_contact_local_normal(i)
		var impulse := -normal * absf(state.get_contact_impulse(i).dot(normal))
		push += impulse
		turn += (state.get_contact_local_position(i) - bot.pelvis.global_position).cross(impulse)
	if not touching:
		boot = null
	elif not push.is_zero_approx() or not turn.is_zero_approx():
		zone = &"Torso"
		feed(bot, push, turn, 1., false)


func advance(bot, dt: float) -> void:
	if age == INF:
		return
	read_pressure(bot)
	age += dt
	# Exact critically damped integration preserves the current angle and
	# velocity on the next impact, including an opposite-side counter.
	var omega := lerpf(29., 21., bot.motion_weight())
	var decay := exp(-omega * dt)
	var slope := speed + angle * omega
	angle = ((angle + slope * dt) * decay).limit_length(.20)
	speed = (speed - slope * omega * dt) * decay
	var gaze := neck_rate + neck * omega
	neck = ((neck + gaze * dt) * decay).limit_length(.18)
	neck_rate = (neck_rate - gaze * omega * dt) * decay
	var knee := omega * .65
	var flex := sink_speed + sink * knee
	var release := exp(-knee * dt)
	sink = minf(.05, (sink + flex * dt) * release)
	sink_speed = (sink_speed - flex * knee * dt) * release
	if age > .72 and stagger.length_squared() < .0004:
		reset()


func support(bot, dt: float) -> void:
	reserve = 1.
	if age == INF or travel.is_zero_approx():
		stagger = Vector2.ZERO
		return
	# The footprint and capture point are both in ring-local coordinates.
	# An unloaded boot (including one resting on a rope) contributes nothing.
	var axis := travel.normalized()
	var margin := -INF
	for corner: Vector2 in bot.support:
		margin = maxf(margin, (corner - bot.capture).dot(axis))
	var outward: float = bot.speed_xz.dot(axis)
	var overrun := 1. - smoothstep(-.30, .0, margin)
	var speed_ratio := smoothstep(.18, 1.4, outward)
	var tilt := Vector2(bot.pelvis.basis.y.x, bot.pelvis.basis.y.z).dot(axis)
	# Don't attribute a whole retreat to a brush. Compare the incoming
	# change in speed to the pendulum speed of this particular chassis.
	var load := smoothstep(0., .055, travel.length() / sqrt(bot.B.GRAVITY * bot.hip_height))
	load *= 1. - smoothstep(.72, 1.04, age)
	# Swing the free arms against the *current* movement of the chassis.
	# As a new sole takes the load, let the shoulders trail the change
	# of direction. A passing glove alone cannot trigger the gesture.
	var line: Vector3 = bot.pelvis.basis.inverse() * Vector3(bot.speed_xz.x, 0., bot.speed_xz.y)
	var spill := load * overrun * smoothstep(.38, 1.35, outward)
	spill *= lerpf(.26, 1., smoothstep(.07, .24, tilt))
	var goal := Vector2(line.x, line.z).normalized() * spill
	var response := 10. if goal.length_squared() > stagger.length_squared() else 7.
	stagger = stagger.lerp(goal, 1. - exp(-dt * response))
	# A leg module can retain some of the existing brake while its sole
	# is loaded. It cannot provide extra torque or support in the air.
	var risk := load * overrun * speed_ratio * smoothstep(.015, .18, tilt)
	if risk > .08 and not bot.support.is_empty():
		risk /= bot.leg_support(zone, true)
	reserve = 1. - smoothstep(.08, .85, risk)
	# Don't insert another step when a leg is already in flight. If
	# the new sole cannot catch the mass, check its actual footprint.
	if stepped or age > .24 or bot.support.is_empty() or bot.feet.swing != 0 \
			or margin >= -.09 or outward <= .45 or tilt <= .055:
		return
	# Step under the moving chassis, not along a glancing surface normal.
	var path: Vector2 = bot.speed_xz.normalized()
	var local: Vector3 = bot.pelvis.basis.inverse() * Vector3(path.x, 0., path.y)
	# A requested sidestep in the same direction is already a catch.
	if bot.sidestep * local.z > 0.:
		return
	bot.dynamics.step = Vector2(local.x, local.z).normalized() * lerpf(.68, .95, speed_ratio) * load
	bot.dynamics.step_time = .23
	stepped = true


func counterweight(bot) -> void:
	if stagger.is_zero_approx() or bot.evading or bot.yielding or bot.motion.active:
		return
	var target: Dictionary = bot.targets
	target.Torso += .075 * stagger.x
	target.Head += .045 * stagger.x
	for side in ["L", "R"]:
		if not bot.working("Arm" + side):
			continue
		var sign_z := 1. if side == "R" else -1.
		var outside := maxf(0., -sign_z * stagger.y)
		var transfer: float = bot.feet.swing * sin(PI * bot.feet.phase)
		var swing := (.74 - .22 * transfer * sign_z) * absf(stagger.x)
		var reach := swing + .68 * outside
		target["Arm" + side] += .49 * reach
		target["Fore" + side] -= .37 * reach
		bot.line[side] -= sign_z * (.30 * swing + .53 * outside)
