extends RefCounted

# Small joint commands layered on the stance. No body transforms, extra
# impulses or independent animation clock: the tape records the solved pose.
const Punch = preload("res://scripts/PunchMotion.gd")
var cycle := 0.
var blend := 0.
var fatigue := 0.
var gaze := 0.
var threat := 0.
var sway := 0.
var pitch := 0.
var velocity := 0.
var previous_speed := 0.
var weight := 0.
var salute := 0.
var nod := 0.
var shock := 0.
var failed_arms := 0
var active := false


func observe(bot, rival, counting: bool, dt: float) -> void:
	var safe: bool = counting and rival.head_shock and bot.upright() and bot.stamina > 52.
	if safe and not bot.attacking and bot.pelvis.global_position.distance_to(rival.pelvis.global_position) > 1.65:
		salute += dt
		nod = sin(PI * smoothstep(.08, .57, salute)) * .18
	else:
		nod = 0.
		if not counting:
			salute = 0.
	active = bot.upright() and (bot.live or safe)
	if not active:
		pitch = 0.
		velocity = 0.
		previous_speed = 0.
		blend = 0.
		shock = 0.
		sway = 0.
		threat = 0.
		return
	weight = smoothstep(78., 160., bot.total_mass)
	var fatigue_goal := maxf(1. - smoothstep(14., 62., bot.stamina), smoothstep(54., 94., bot.cpu_heat))
	fatigue = move_toward(fatigue, fatigue_goal, dt * 2.)
	var tempo: float = [1., 1.26, .91, .78][bot.boxing.kind]
	cycle = fposmod(cycle + dt * tempo * lerpf(6.7, 4.1, weight) * (1. - .32 * fatigue), TAU)
	var idle: bool = bot.live and bot.mobile() and not (bot.attacking or bot.running or bot.guarding
			or bot.evading or bot.motion.active or bot.yielding or bot.gesture.weight > 0.)
	blend = move_toward(blend, 1. if idle else 0., dt * (3. if idle else 14.))
	sway = blend * sin(cycle) * lerpf(.012, .023, weight)
	var delta: Vector3 = bot.torso.global_basis.inverse() * (rival.torso.global_position - bot.torso.global_position)
	var bearing := clampf(atan2(-delta.z, delta.x), -.47, .47)
	gaze = lerpf(gaze, bearing, 1. - exp(-dt * lerpf(15., 9., weight)))
	threat = move_toward(threat, rival.windup if rival.attacking else 0., 8. * dt)
	var speed: float = bot.chassis_velocity().dot(bot.pelvis.global_basis.x)
	var braking := clampf(previous_speed - speed, -.5, .5)
	previous_speed = speed
	var arms := int(not bot.working(&"ArmL")) + int(not bot.working(&"ArmR"))
	if arms > failed_arms:
		shock = .11
	failed_arms = arms
	shock = move_toward(shock, 0., .45 * dt)
	var spring := lerpf(19., 13., weight)
	velocity -= braking * (.58 + .24 * weight)
	velocity -= dt * (spring * spring * pitch + 1.12 * spring * velocity)
	pitch = clampf(pitch + dt * velocity, -.12, .12)


func load_turn(bot) -> float:
	if not active or not bot.attacking or bot.feint:
		return 0.
	if bot.technique == Punch.STRAIGHT and bot.hand == bot.lead_hand:
		return 0.
	if bot.technique not in [Punch.HOOK, Punch.OVERHAND, Punch.UPPERCUT, Punch.STRAIGHT, Punch.LARIAT]:
		return 0.
	var carry := 0.
	if not bot.connected and bot.release_time >= 0.:
		carry = sin(PI * smoothstep(0., .23, bot.strike_time - bot.release_time))
	return (.05 + .045 * weight) * (carry - bot.windup)


func sink() -> float:
	return blend * (.025 * fatigue + (.006 + .004 * weight) * (1. - cos(cycle * 2.))) + shock * .19


func pose(bot) -> void:
	if not active or not bot.upright():
		return
	var targets: Dictionary = bot.targets
	targets.Torso += pitch - blend * fatigue * .065 - shock * .42
	targets.Head += pitch * .58 + threat * .044 - nod + shock
	if bot.attacking or bot.guarding:
		return
	for side in ["L", "R"]:
		if not bot.working("Arm" + side):
			continue
		var pulse := blend * sin(cycle + (.7 if side == "R" else -.7))
		targets["Arm" + side] += pulse * .058 - blend * fatigue * .14
		targets["Fore" + side] -= pulse * .055 + blend * fatigue * .22
