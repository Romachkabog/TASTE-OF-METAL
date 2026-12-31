# Read the referee after the brains decide, before the motors tick.
extends "res://scripts/StepJabRig.gd"

const RoundPhase = preload("res://scripts/Referee.gd").Phase
const Show = preload("res://scripts/ShowMove.gd")
const Ringside = preload("res://scripts/motion/RingsideMotion.gd")
var ringside: Ringside
var run_enabled := true
var sprinting := preload("res://scripts/motion/RunMotion.gd").new()
var turn_enabled := true
var walk_enabled := true
var walking := preload("res://scripts/motion/WalkMotion.gd").new()
var close_enabled := true
var close_guard := preload("res://scripts/motion/CloseGuard.gd").new()
var drift := 0.
var side_sign := 1.
var beat := 0.
var tempo := 0.
var circling := false
var turn_in := 0.
var swagger := 0.
var showing := false
var shown := false
var show_time := 0.


func reset(
	use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null, plan: Stance = null
) -> void:
	walking.reset()
	ringside = null
	sprinting.reset()
	drift = 0.
	side_sign = -1. if opponent else 1.
	beat = 0.
	tempo = 0.
	circling = false
	close_guard.reset()
	turn_in = 1.28 if opponent else 1.65
	swagger = 0.
	showing = false
	shown = false
	show_time = 0.
	super(use_heavy, carried_hp, design, plan)


func start_rhythm(match_seed: int, round_number: int) -> void:
	# Local RNG keeps movement independent of chip decisions and component wear.
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed + 7919 * round_number
	var delayed := bool(rng.randi() % 2) == opponent
	beat = rng.randf_range(-.24, .24) + (1.55 if delayed else 0.)
	tempo = 1. + rng.randf_range(.025, .049) * (1. if delayed else -1.)


func _physics_process(dt: float) -> void:
	var ring = get_parent()
	var stage: int = ring.judge.phase
	var other = ring.rig if opponent else ring.rival
	var clearing: bool = stage == RoundPhase.RECOVERY and upright() and not other.upright()
	if stage in [RoundPhase.FIGHT, RoundPhase.COUNT] or clearing:
		if tempo == 0.:
			start_rhythm(ring.match_seed, ring.judge.round_number)
		if upright():
			var pace := lerpf(5.1, 3.6, motion_weight())
			beat = fposmod(beat + dt * pace * tempo * (1. - .18 * dynamics.fatigue), TAU)
		perform(other, stage == RoundPhase.COUNT, ring.judge.knockdowns[1 - int(opponent)], dt, clearing)
	else:
		withdraw()
		shown = false
	if ringside:
		ringside.advance(self, ring, dt)
	var entering := ringside != null and stage == RoundPhase.INTRO
	if walk_enabled and (stage in [RoundPhase.FIGHT, RoundPhase.RETURNING] or clearing or entering):
		walking.advance(self, dt)
	else:
		walking.reset()
	if run_enabled and stage == RoundPhase.FIGHT:
		sprinting.advance(self, dt)
	else:
		sprinting.reset()
	super(dt)


func withdraw() -> void:
	close_guard.reset()
	if showing:
		gesture.stop()
	showing = false
	show_time = 0.
	drift = 0.
	swagger = 0.
	posture.request = Vector2.ZERO


func perform(other, counting: bool, knockdowns: int, dt: float, clearing := false) -> void:
	if not counting:
		shown = false
	if not upright() or not mobile() or attacking or running or guarding or evading or yielding \
			or motion.active or stagger > 0. or brace_time_left > 0. or not kit:
		withdraw()
		return
	var delta: Vector3 = (other.pelvis.global_position - pelvis.global_position).slide(Vector3.UP)
	var distance := delta.length()
	# Separate thresholds prevent flip-flopping as the hips sway at the edge of reach.
	if distance <= 1.36:
		circling = false
	elif distance >= 1.51:
		circling = true
	var safe_show: bool = counting and other.head_shock and other.phase == Phase.DOWN \
			and distance > 1.72 and stamina > 52. and working("ArmR") and working("ArmL")
	if counting and not safe_show:
		withdraw()
		return
	var ready := 1. - smoothstep(1.18, 1.95, distance)
	posture.request = Vector2(.052 * sin(beat), .042 * sin(beat + .9)) * (1. - .54 * ready)
	if clearing:
		# Follow the opponent's rise without crowding the hands or feet.
		# The referee's step back takes precedence over this lateral walk.
		close_guard.reset()
		var local := global_basis.inverse() * delta
		heading = rotate_toward(heading, atan2(-local.z, local.x), 1.65 * dt)
		if distance < 2.:
			drift = 0.
			return
	elif safe_show:
		close_guard.reset()
		var local := global_basis.inverse() * delta
		heading = rotate_toward(heading, atan2(-local.z, local.x), 1.85 * dt)
		# Alternate a single challenge with a silent walk on the next count.
		if knockdowns % 2 == 1 and not shown and distance > 2. and stance_loaded() and feet.swing == 0:
			showing = true
			shown = true
		if showing:
			show_time += dt
			gesture.sample(self, Show.THREAT, show_time / 1.32)
			if show_time >= 1.32:
				gesture.stop()
				showing = false
		swagger = move_toward(swagger, 1., dt * 2.6)
	else:
		if showing:
			gesture.stop()
		showing = false
		show_time = 0.
		swagger = 0.
		if close_enabled and entry_guard <= 0. and not unbalanced_air:
			close_guard.advance(self, distance, dt)
		else:
			close_guard.reset()
	# Tactical requests, including retreat during a count, always win.
	if stride != 0. or sidestep != 0. or showing or not circling or other.attacking:
		drift = 0.
		return
	var at := pelvis.global_position
	var tangent := pelvis.global_basis.z.slide(Vector3.UP).normalized()
	turn_in -= dt
	if turn_in <= 0. and (feet.swing == 0 or feet.phase >= .82):
		side_sign *= -1.
		turn_in = 1.75 + .35 * sin(beat)
	var limit := B.RING_HALF_SIZE - Vector2(.35, .35)
	var next := at + tangent * side_sign * .56
	if absf(next.x) > limit.x or absf(next.z) > limit.y:
		side_sign = -1. if at.dot(tangent) > 0. else 1.
		turn_in = 1.5
	var pace := .84 if counting else lerpf(.76, .42, ready)
	if clearing:
		if not Motion.space(self, Vector2(0., side_sign)):
			if not Motion.space(self, Vector2(0., -side_sign)):
				drift = 0.
				return
			side_sign *= -1.
			turn_in = 1.5
		pace = .60
	drift = move_toward(drift, side_sign * pace, dt * 3.6)


func travel_request() -> Vector2:
	feet.run_motion = sprinting if run_enabled else null
	var move := super()
	if drift != 0. and move == Vector2.ZERO:
		move.y = drift * lerpf(.62, 1., smoothstep(0., 25., stamina))
	var along := absf(move.x) > .1 or absf(feet.intent.x) > .1 \
			or (feet.swing != 0 and absf(feet.finish.x - feet.start.x) > .07)
	var across := turn_enabled and relaxed <= 0. and (absf(move.y) > .1 or absf(feet.intent.y) > .1 \
			or (feet.flank_step and feet.swing != 0) or absf(angle_difference(pelvis.rotation.y, heading)) > .295)
	if ringside and ringside.phase == RoundPhase.RETURNING and relaxed > 0.:
		# A broad pair of soles can hold the chassis at an angle where
		# the gait no longer permits a forward or backward stride.
		across = turn_enabled and (absf(angle_difference(pelvis.rotation.y, heading)) > .38 \
				or (feet.pivot and feet.swing != 0))
	feet.load_step = walk_enabled and not attacking and not running and not motion.active \
			and not evading and (along or across)
	feet.flank_step = across and feet.load_step
	return move


func transfer_burst() -> bool:
	return run_enabled


func step_contact(foot: RigidBody3D) -> bool:
	if not feet.flank_step:
		return super(foot)
	return foot_down(foot) and floor_contact(foot)


func aim(reach: float) -> void:
	super(reach)
	close_guard.apply(self)
	walking.apply(self)
	if ringside:
		ringside.apply(self)
	if run_enabled:
		sprinting.apply(self)
	if swagger <= 0. or not upright() or live or attacking:
		return
	var weight := swagger * (1. - gesture.weight)
	targets.Head -= .11 * weight
	targets.Torso += .09 * weight
	for side in ["R", "L"]:
		var sign_z := 1. if side == lead_hand else -1.
		var arc := sign_z * .24 * sin(beat)
		targets["Arm" + side] = lerpf(targets["Arm" + side], -.13 + arc, weight)
		targets["Fore" + side] = lerpf(targets["Fore" + side], .52 + arc, weight)
