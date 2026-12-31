extends RefCounted

# Small joint commands layered on the stance. No body transforms, extra
# impulses or independent animation clock: the tape records the solved pose.
const ImpactResponse = preload("res://scripts/motion/ImpactResponse.gd")
const GuardReturn = preload("res://scripts/motion/GuardReturn.gd")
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

# Local response: x = chest roll, y = chest twist, z = neck turn.
var deflection := Vector3.ZERO
var rate := Vector3.ZERO
var compression := 0.
var reaction: ImpactResponse
var recoil_scale := Vector2.ONE
var step := Vector2.ZERO
var step_time := 0.
var landing := 0.
var stepping := false
var cover: GuardReturn
var guard_side := 0.
var guard_load := 0.
var link := 0.
var body_next := false
var counter_recovery := false
var counter_follow := false
var level_change := 0.
var level_gap := 0.
var last_hand := ""


# Sample once before the hook. Do not copy the defender's recoil into
# the knees or chase a changing target after the line is committed.
func prepare_level(attacker_y: float, defender_y: float) -> void:
	var gap := attacker_y - defender_y
	level_gap = signf(gap) * smoothstep(.12, .25, absf(gap))


func can_link(bot) -> bool:
	return (
		bot.kit != null and bot.live and bot.upright() and bot.connected
		and bot.outcome == bot.Outcome.LANDED and not bot.low_target
		and bot.technique in [Punch.STRAIGHT, Punch.STEP_JAB, Punch.HOOK, Punch.UPPERCUT, Punch.OVERHAND]
		and bot.stagger <= 0. and not bot.yielding and bot.planted()
		and bot.working("ArmL") and bot.working("ArmR")
	)


func load_link(side: String, progress: float) -> void:
	if progress <= .50:
		return
	last_hand = side
	link = smoothstep(.50, .98, progress)


func fade_link(bot, dt: float) -> void:
	if link <= 0. and level_change <= 0.:
		return
	if not bot.live or not bot.upright() or bot.yielding or bot.stagger > 0. or bot.motion.active or bot.running or bot.evading:
		link = 0.
		level_change = 0.
		return
	# Ease into the knees as the hook folds. Carry the dip into the
	# next draw, then leave the rest of the stroke to its own leg drive.
	var prepare: bool = body_next and link > 0. and bot.high_target and bot.technique == Punch.HOOK and can_link(bot)
	var speed := 14. if bot.guarding else (10. if bot.attacking else 2.8)
	if prepare and not bot.attacking:
		speed = 1.4
	link = move_toward(link, 0., dt * speed)
	var depth := smoothstep(.0, .65, link) if prepare else 0.
	level_change = move_toward(level_change, depth, dt * 6.)


func link_turn() -> float:
	return link * (.105 if last_hand == "R" else -.105)


func absorb(bot, hit) -> void:
	if not bot.upright():
		return
	# Jolt already delivered the impulse. Here J/m controls only the pose
	# and the request to the ordinary footwork controller.
	var load := clampf(hit.impulse / maxf(bot.total_mass, 1.), 0., .92)
	var head: bool = hit.zone == &"Head"
	var body: bool = hit.zone == &"Torso"
	if hit.blocked:
		if cover:
			cover.receive(bot, hit, load)
		else:
			guard_side = 1. if hit.zone == &"ArmR" else -1.
			guard_load = minf(.18, guard_load + load * .32)
		velocity = minf(2.4, velocity + load * 3.2)
	if reaction:
		if body:
			# Preserve the AI interruption signal independently of the joint targets.
			var height := maxf(bot.pelvis.position.y, .1)
			bot.shock = minf(atan2(load, sqrt(bot.B.GRAVITY * height)), bot.B.MAX_MATCH_SHOCK)
		reaction.receive(bot, hit)
		return
	if not hit.blocked and (head or body or hit.impulse >= 24.):
		var inertia := clampf(112. / maxf(bot.total_mass, 1.), .68, 1.32)
		recoil_scale = inertia * (Vector2(.65, 1.16) if head else Vector2(.64, .37))
	var frame: Basis = bot.pelvis.global_basis.inverse()
	var direction: Vector3 = hit.drive.normalized()
	if direction.is_zero_approx():
		direction = hit.contact_direction
	var axis: Vector3 = frame * direction
	var point: Vector3 = frame * (hit.impact - bot.torso.global_position)
	var side := clampf(point.z / .33, -1., 1.)
	var turn := clampf(point.cross(axis).y / .32, -1., 1.)
	var strength := load * (.40 if hit.blocked else 1.)
	var roll := axis.z + side * (.18 if head else -.33)
	var response := Vector3(roll * 3.2, turn * 6., turn * (10. if head else 1.5))
	rate = (rate + response * strength).limit_length(7.)
	compression = minf(.058, compression + strength * (.102 if body else .038))
	if not hit.blocked and load > .30 and axis.x < -.44 and (head or body):
		step = Vector2(axis.x, axis.z).normalized() * lerpf(.68, .93, smoothstep(.30, .68, load))
		if not stepping:
			step_time = .23


func foot_request(bot, request: Vector2, dt: float) -> Vector2:
	if step_time <= 0.:
		stepping = false
		return request
	step_time = maxf(0., step_time - dt)
	if (not bot.live or not bot.mobile() or bot.attacking or bot.evading or bot.running
			or bot.motion.active or bot.yielding or not bot.Motion.space(bot, step.normalized())):
		step_time = 0.
		stepping = false
		return request
	if stepping and bot.feet.swing != 0:
		# Hold the request through double support so braking cannot abort toe-off.
		if bot.feet.phase < .15:
			return step
		stepping = false
		step_time = 0.
		return request
	if bot.feet.swing != 0 or not bot.Motion.supported(bot):
		return request
	stepping = true
	return step


func settle(bot, dt: float) -> void:
	# Bend on approach to touchdown, then unload over the following beat.
	var load := 0.
	if bot.feet.swing != 0 and not bot.feet.sprint_step:
		load = smoothstep(.62, .94, bot.feet.phase) * minf(1., bot.feet.intent.length())
	landing = move_toward(landing, load * (.004 + .006 * weight), dt * .062)
	if cover:
		cover.advance(bot, dt)
	guard_load = move_toward(guard_load, 0., dt * .74)
	if reaction:
		# Both fighters read the same completed solver step before either
		# can release a pushing foot or start a new action.
		reaction.advance(bot, dt)
		deflection = Vector3(reaction.angle.x, reaction.angle.y, reaction.neck.x)
		return
	compression = move_toward(compression, 0., dt * .19)
	var spring := lerpf(23., 16., weight)
	rate -= dt * (spring * spring * deflection + 1.24 * spring * rate)
	deflection = (deflection + dt * rate).limit_length(.21)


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
		if reaction:
			reaction.reset()
		step_time = 0.
		stepping = false
		landing = 0.
		compression = 0.
		rate = Vector3.ZERO
		deflection = Vector3.ZERO
		if cover:
			cover.reset()
		guard_load = 0.
		recoil_scale = Vector2.ONE
		pitch = 0.
		velocity = 0.
		previous_speed = 0.
		blend = 0.
		shock = 0.
		sway = 0.
		threat = 0.
		return
	weight = bot.motion_weight()
	settle(bot, dt)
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
	var bounce := (.006 + .004 * weight) * (1. - cos(cycle * 2.))
	var dip := (.055 + .035 * maxf(0., level_gap)) * level_change
	var yield_height := reaction.sink if reaction else 0.
	return yield_height + dip + landing + compression + blend * (.025 * fatigue + bounce) + shock * .19


func pose(bot) -> void:
	if not active or not bot.upright():
		return
	var targets: Dictionary = bot.targets
	var lean := (.105 + .075 * maxf(0., level_gap)) * level_change
	if reaction:
		targets.Torso += reaction.angle.z
		targets.Head += reaction.angle.z * .56 + reaction.neck.y
	targets.Torso += pitch - lean - blend * fatigue * .065 - shock * .42
	targets.Head += pitch * .58 + threat * .044 - nod + shock
	if bot.guarding and cover:
		cover.apply(bot)
	elif bot.guarding and guard_load > 0.:
		var side := "R" if guard_side > 0. else "L"
		targets["Arm" + side] -= guard_load
		targets["Fore" + side] += guard_load * .4
	if bot.attacking or bot.guarding:
		return
	if reaction:
		reaction.counterweight(bot)
	for side in ["L", "R"]:
		if not bot.working("Arm" + side):
			continue
		# Counter-swing follows the loaded foot and fades as the stance closes.
		var counter: float = bot.feet.pump * blend * (1. if side == "L" else -1.)
		var pulse := blend * sin(cycle + (.7 if side == "R" else -.7))
		targets["Arm" + side] += counter + pulse * .058 - blend * fatigue * .14
		targets["Fore" + side] -= counter * .5 + pulse * .055 + blend * fatigue * .22
