extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

const Program = preload("res://scripts/ChipProgram.gd")
const Action = Program.Action
const Stance = Program.Stance
var trick_delay := 0.
var bait_exit := false
var tricks := 0
const Style = Program.Style
const AIMS := [Action.ADAPT, Action.HEAD, Action.BODY, Action.LEGS]
const Punch = Rig.Punch

var program: Program
const Scheduler = preload("res://scripts/ChipScheduler.gd")
var cpu: Scheduler
var throttle := 0.0
var active_slot := -1
var active_action := -1
var combo := preload("res://scripts/ComboRun.gd").new()
var displayed_for := 0.0
var activations := []
var timers := []
var rng := RandomNumberGenerator.new()
var wait_time := 0.0
var guard_time := 0.0
var resting := false
var strikes := 0
var stats := Rig.RoundStats.new()
var source_slot := -1
var blocks := 0
var next_hand := "R"
var last_lead := ""
var reaction := 0.0
var clear_time := 0.0
var escape_axis := Vector2.ZERO
var retreat_stride := 0.
var escape_time := 0.
var exit_time := 0.0
var orbit_time := 0.0
var orbit_delay := 0.0
var direction := 1.0
var combinations := 0
var flanks := 0
var last_high := true
var last_aim_high := false
var previous_technique := -1
var exiting := false
var opening_range := B.OPENING_READ
var entry := -1
var entry_time := 0.
var entry_origin := Vector3.ZERO
var defended := false
var counters := 0
var pursuit := 0.
var bursts := 0


func _init(
	seed_value: int,
	configuration: Program = null,
	clock := B.CPU_CLOCK_MHZ,
	modules: Rig.Rack = null
) -> void:
	activations.resize(Program.SIZE)
	activations.fill(0)
	timers.resize(Program.SIZE)
	timers.fill(0.)
	program = configuration.copy() if configuration else Program.new()
	# Only chips which can start from distance commit before the two
	# fighters have had a chance to read one another's stance.
	for slot in program.slots:
		if (
			program.live(slot)
			and (
				slot.action in Program.RUNS
				or slot.action in Program.JUMPS
				or slot.action == Action.DASH
			)
		):
			opening_range = B.RUN_RANGE
			break
	cpu = Scheduler.new(program, clock, modules)
	throttle = cpu.delay
	reaction = throttle
	rng.seed = seed_value
	wait_time = rng.randf_range(0.1, 0.45)
	next_hand = "R" if rng.randf() < 0.5 else "L"
	next_hand = opening_hand(next_hand)
	orbit_delay = rng.randf_range(0.65, 2.0)
	direction = 1.0 if rng.randf() < 0.5 else -1.0


func opening_hand(fallback: String) -> String:
	return [fallback, "L", "R"][program.style.values[Style.HAND]]


func stop(bot: Rig) -> void:
	clear_time = 0.
	escape_time = 0.
	bait_exit = false
	combo.stop("Бой остановлен")
	bot.dynamics.body_next = false
	cpu.samples.fill(false)
	if cpu.trace:
		cpu.trace.latest.clear()
	entry = -1
	defended = false
	bot.running = false
	bot.short_entry = false
	bot.bracing_entry = false
	bot.tracking_error = 0.
	bot.sidestep = 0.0
	bot.stride = 0.0
	bot.guarding = false
	guard_time = 0.0


func step_aside(bot: Rig, other: Rig) -> void:
	stop(bot)
	if not bot.upright():
		return
	if bot.attacking:
		bot.recoil()
	var distance := bot.pelvis.global_position.distance_to(other.pelvis.global_position)
	if distance < 2.0 and absf(bot.pelvis.global_position.x) < 2.0:
		bot.stride = -0.82


# A lateral burst is a finite sequence of actual steps. Prefer the side
# that leaves room for the next step and puts the ropes behind the rival.
func circle(bot: Rig, other: Rig, distance: float, dt: float) -> void:
	var gait := bot.boxing.gait
	orbit_delay -= dt * (1.70 if gait == Stance.CIRCLE else (.64 if gait == Stance.PRESS else 1.))
	orbit_time = maxf(orbit_time - dt, 0.)
	var at := bot.pelvis.global_position
	var tangent := bot.pelvis.global_basis.z.slide(Vector3.UP).normalized()
	var border := B.RING_HALF_SIZE - Vector2(.33, .31)
	var starting := orbit_time <= 0 and orbit_delay <= 0 and distance < 1.78
	var flank: int = program.style.values[Style.FLANK]
	if starting and flank:
		direction = -1. if flank == 1 else 1.
	var next := at + tangent * direction * .57
	var near_edge := absf(next.x) > border.x or absf(next.z) > border.y
	if starting:
		if near_edge or at.dot(tangent) * direction > .44:
			direction *= -1
		elif (
			program.readout.missing.get(&"ArmL", false)
			!= program.readout.missing.get(&"ArmR", false)
		):
			# Circle toward a disabled shoulder, using the opponent's actual facing.
			var open_side := (
				other.pelvis.global_basis.z * (1. if program.readout.missing.ArmR else -1.)
			)
			direction = 1. if open_side.dot(tangent) > 0. else -1.
		elif bot.outcome == Rig.Outcome.BLOCKED:
			direction = -1. if bot.hand == "R" else 1.
		elif not flank and rng.randf() < .4:
			direction *= -1
		orbit_time = rng.randf_range(.86, 1.45)
		orbit_delay = orbit_time + rng.randf_range(.36, 1.16)
		flanks += 1
	elif orbit_time > 0 and near_edge and at.dot(tangent) * direction > .28:
		orbit_time = 0.
		direction *= -1
	var pace := 1.34 if other.attacking or other.guarding else 1.12
	# On a missed swing step across the line rather than chasing the gloves.
	if other.outcome == Rig.Outcome.MISSED and other.counter_window > 0.:
		pace = 1.48
	if gait == Stance.CIRCLE:
		pace *= 1.16
	elif gait == Stance.PRESS:
		pace *= .65
	bot.sidestep = direction * pace if orbit_time > 0 else 0.
	if absf(at.x) > border.x or absf(at.z) > border.y:
		bot.sidestep = clampf(-at.dot(tangent) * 1.4, -1.2, 1.2)


func slip(bot: Rig, other: Rig) -> void:
	# Leave the feet under the hips for a planned answer to a high straight.
	# A body shot still needs a full step off the line.
	var compact := combo.preparing_counter() and other.high_target \
			and other.technique in [Punch.STRAIGHT, Punch.STEP_JAB] \
			and bot.foot_down(bot.forward_foot) and bot.foot_down(bot.rear_foot) \
			and bot.pelvis.global_position.distance_to(other.pelvis.global_position) >= .96
	bot.evade(bot.slip_side(other), compact)


func evade_high(bot: Rig, other: Rig) -> void:
	if (
		not other.attacking
		or not other.high_target
		or other.release_time >= 0
		or other.extension > .64
	):
		return
	slip(bot, other)


func cancel_entry(bot: Rig) -> void:
	combo.stop("Сближение сорвано")
	entry = -1
	bot.running = false
	bot.bracing_entry = false
	bot.short_entry = false
	bot.stride = 0.
	bot.sidestep = 0.
	wait_time = .24


# A chip requests an approach. Only commit when the striking surface can
# reach the predicted lane. A dodge after commitment can still beat it.
func approach(bot: Rig, other: Rig, distance: float, error: float, dt: float) -> void:
	entry_time += dt
	var head := entry == Action.HEADBUTT
	var ram := entry == Action.RAM
	var limit := B.RUSH_STEP_LIMIT if entry == Action.RUSH else B.RUN_LIMIT
	var unsafe := not bot.mobile() or bot.yielding or bot.stagger > 0. or other.unbalanced_air
	if (
		(head and bot.hp.Head < bot.capacity.Head * B.MIN_HEAD_RATIO)
		or (ram and not bot.working(&"ArmR"))
		or not other.upright()
		or not other.working(&"Head")
		or entry_time > (B.HEAD_STEP_LIMIT if head else limit)
		or error > .42
		or unsafe
	):
		cancel_entry(bot)
		return
	var axis := bot.pelvis.global_basis.x.slide(Vector3.UP).normalized()
	var across := axis.cross(Vector3.UP)
	var relative := other.chassis_velocity() - bot.chassis_velocity()
	var closing := -relative.dot(axis)
	var offset := other.pelvis.global_position - bot.pelvis.global_position
	var to_body := ram or (entry == Action.RUSH and not rush_high(other))
	var target: RigidBody3D = other.torso if to_body else other.get_node("Head")
	var lane := (target.global_position - bot.pelvis.global_position).dot(across)
	var horizon := .10 if ram else (.23 if head else .16)
	var future := lane + relative.dot(across) * horizon
	var width := B.RAM_LANE if ram else (B.BUTT_LANE if head else B.RUSH_LANE)
	var reach := 1.035
	if ram:
		reach = .94 + .26 * maxf(0., 1. - bot.step_rate)
	elif head:
		reach = .745
	var trigger := reach + clampf(closing, 0., 1.25) * .10
	if head:
		trigger = clampf(trigger, .80, .84)
	# Account for the actual visor or chest leaning away and for a retreat
	# during the wind-up. Do not extrapolate the striking limb itself.
	var retreat := maxf(0., other.chassis_velocity().dot(axis) - .24)
	trigger -= minf(.18, retreat * horizon)
	trigger -= maxf(0., (target.global_position - other.pelvis.global_position).dot(axis) - .035)
	bot.sidestep = 0.
	bot.stride = .82 if entry == Action.HEADBUTT else 1.48
	if (
		offset.dot(axis) <= 0.
		or distance > (B.HEAD_RANGE + .06 if head else B.RUN_RANGE + .12)
		or (distance <= reach + .12 and closing < -.36)
	):
		cancel_entry(bot)
		return
	var aligned := absf(lane) <= width and absf(future) <= width
	if head:
		# Slower boots need a little more time to clear both gloves.
		var sweep_at := B.HEAD_STEP + .125 * maxf(0., 1. - bot.step_rate)
		bot.bracing_entry = distance <= (B.HEAD_RANGE if bot.bracing_entry else sweep_at)
		if (
			bot.bracing_entry
			and (
				not aligned
				or absf(target.global_position.y - bot.get_node("Head").global_position.y) > .27
			)
		):
			cancel_entry(bot)
			return
	elif ram and distance < 1.67:
		bot.bracing_entry = true
	if distance > trigger:
		return
	if not aligned:
		cancel_entry(bot)
		return
	if not head:
		var travel := (bot.pelvis.global_position - entry_origin).dot(axis)
		var speed := bot.chassis_velocity().dot(axis)
		var required := B.RAM_MIN_SPEED if ram else B.MIN_RUN_SPEED
		# Speed dips during weight transfer. Finish the step while there
		# is still room, then recheck the lane and actual chassis speed.
		if not ram and distance > reach - .10 and closing > 0. and speed < required:
			return
		if (
			travel < B.MIN_RUN_TRAVEL
			or speed < required
			or (ram and closing < B.RAM_MIN_CLOSING)
		):
			cancel_entry(bot)
			return
	var action := entry
	entry = -1
	bot.running = false
	launch(bot, other, action)


func burst(bot: Rig, action: int) -> bool:
	var move := Rig.Motion.CUT
	if action == Action.DASH:
		move = Rig.Motion.DASH
	elif action == Action.BOUNCE:
		move = Rig.Motion.BACK
	if not bot.motion.start(bot, move, direction):
		return false
	bursts += 1
	guard_time = 0.
	exit_time = 0.
	orbit_time = 0.
	defended = action != Action.DASH
	wait_time = .28
	return true


func decide(bot: Rig, other: Rig, dt: float) -> void:
	# The AI retains its range command between sensor updates.
	if escape_time > 0.:
		bot.stride = retreat_stride
	choose_move(bot, other, dt)
	bot.dynamics.counter_recovery = combo.after_counter() and not bot.attacking
	# Only preview an explicit level change. The chip still decides if
	# and when the next punch can start, and which technique to use.
	bot.dynamics.body_next = (
		combo.active and combo.step + 1 < combo.plan.moves.size()
		and combo.plan.moves[combo.step] == Action.HOOK
		and combo.plan.moves[combo.step + 1] in [Action.BODY, Action.RIBS]
		and bot.stamina >= combo.plan.reserve and not bot.guarding
	)
	retreat_stride = bot.stride
	escape_time = maxf(0., escape_time - dt)
	if (not bot.upright() or not bot.mobile() or bot.attacking or bot.running
			or bot.evading or bot.motion.active or bot.yielding or bot.stride > 0.):
		escape_time = 0.
		return
	if bot.stride < 0. or escape_time > 0. or clear_time > 0.:
		steer_retreat(bot, other)


# Replace a blocked retreat with an ordinary step along the ropes.
# Keep the chosen side through toe-off, even when the opponent turns.
func steer_retreat(bot: Rig, other: Rig) -> void:
	var at := bot.pelvis.global_position
	var pos := Vector2(at.x, at.z)
	var gap := B.RING_HALF_SIZE - pos.abs()
	if gap.x > .48 and gap.y > .48:
		escape_time = 0.
		return
	var front := Rig.Motion.world_axis(bot, Vector2.RIGHT)
	var forward := Vector2(front.x, front.z)
	var lateral := Vector2(-forward.y, forward.x)
	var request := forward * bot.stride + lateral * bot.sidestep
	var blocked_x := gap.x < .48 and request.x * signf(pos.x) > .08
	var blocked_z := gap.y < .48 and request.y * signf(pos.y) > .08
	if escape_time <= 0.:
		if not blocked_x and not blocked_z:
			return
		var tangent := Vector2.DOWN if blocked_x and (not blocked_z or absf(request.x) >= absf(request.y)) else Vector2.RIGHT
		var delta := other.pelvis.global_position - at
		var rival := Vector2(delta.x, delta.z)
		var prefer := -pos.dot(tangent) * .55 - rival.dot(tangent) * 1.4
		if absf(prefer) <= .12:
			prefer = lateral.dot(tangent) * direction
		escape_axis = tangent if prefer >= 0. else -tangent
		escape_time = .57
	if pos.dot(escape_axis) + .54 > B.RING_HALF_SIZE.dot(escape_axis.abs()) - .22:
		escape_axis = -escape_axis
	var normal := escape_axis.orthogonal()
	var clearance := gap.dot(normal.abs())
	var inward := clampf((.29 - clearance) * 2., 0., .48)
	var travel := escape_axis * 1.12 - normal * signf(pos.dot(normal)) * inward
	bot.stride = travel.dot(forward)
	bot.sidestep = travel.dot(lateral)


func choose_move(bot: Rig, other: Rig, dt: float) -> void:
	trick_delay = maxf(0., trick_delay - dt)
	if last_lead != bot.lead_hand:
		if last_lead != "" or bot.lead_hand != "R":
			next_hand = opening_hand(bot.lead_hand)
		last_lead = bot.lead_hand
	combo.update(bot, other, dt, entry >= 0)
	for i in timers.size():
		if timers[i] > 0.:
			timers[i] = maxf(0., timers[i] - dt)
	# Both rigs face local +X. Track the rival's pelvis on the canvas.
	var delta := (
		bot.global_basis.inverse() * (other.pelvis.global_position - bot.pelvis.global_position)
	)
	delta.y = 0
	var distance := delta.length()
	if bot.upright():
		cpu.tick(bot, other, distance, dt, timers)
		throttle = cpu.delay
	var desired := atan2(-delta.z, delta.x)
	# Angle the approach into a circling opponent, then commit before the punch.
	if entry == Action.RUSH and distance > 1.35:
		var lag := angle_difference(bot.pelvis.rotation.y, desired)
		desired += clampf(1.25 * lag, -.24, .24) * smoothstep(1.35, 1.80, distance)
	# Committed punches cannot track a circling opponent indefinitely.
	var error := absf(angle_difference(bot.pelvis.rotation.y, desired))
	bot.tracking_error = error
	var lean := bot.pelvis.basis.y.angle_to(Vector3.UP)
	var turn_rate := .22 if bot.attacking else (1.65 if bot.guarding else 3.4)
	turn_rate *= 1. - .66 * smoothstep(.14, .38, lean)
	bot.heading = rotate_toward(bot.heading, desired, dt * turn_rate)
	if bot.upright() and not bot.attacking and entry < 0 and not bot.motion.active:
		circle(bot, other, distance, dt)
		# Stop mirroring an orbit when both boxers have drifted out of reach.
		if distance > B.ATTACK_DISTANCE and not resting and wait_time <= 0.:
			pursuit += dt
			bot.sidestep *= 1. - .83 * smoothstep(.18, .64, pursuit)
		else:
			pursuit = 0.
	# Only read the level of a punch once its extension is over. A new combination
	# can exploit a repeated guard without bypassing the actual arm colliders.
	if other.attacking and other.release_time >= 0:
		last_high = other.high_target
	if strikes > 0 or distance < opening_range:
		wait_time -= dt
	displayed_for -= dt
	if displayed_for <= 0:
		active_slot = -1
	guard_time -= dt
	reaction -= dt
	if other.unbalanced_air:
		bot.release_guard = 0.16
	if not bot.upright():
		stop(bot)
		return
	if bot.motion.active and not bot.attacking:
		return
	if entry >= 0:
		# A telegraphed attack can interrupt a long approach, but only if
		# the installed program actually has a matching defensive rule.
		var interrupt := -1
		if (
			other.attacking
			and other.release_time < 0
			and distance > (1.02 if entry == Action.RAM else 1.15)
			and reaction <= 0.
		):
			interrupt = program.choose(bot, other, distance, false, timers, cpu.samples)
		if interrupt < 0 or program.slots[interrupt].action not in Program.DEFENSE:
			approach(bot, other, distance, error, dt)
			return
		cancel_entry(bot)
		wait_time = .09
	if bot.attacking:
		# Commit to the line on entry. Only step off it once the glove is returning.
		bot.stride = 0.
		bot.sidestep = 0.
		if bot.feint:
			if bot.feint == Stance.BAIT and bot.release_time >= 0. and not Program.at_ropes(bot):
				bot.stride = -.94
				bait_exit = true
			return
		if bot.technique == Punch.RETREAT:
			if not Program.at_ropes(bot):
				bot.stride = bot.retreat_stride(bot.strike_time)
		elif bot.release_time < 0:
			if bot.technique == Punch.RUSH and distance > .93:
				bot.stride = 1.18
			elif Punch.charge(bot.technique) and distance > .64:
				bot.stride = .84
			elif (
				bot.technique == Punch.LARIAT
				and bot.strike_time < .17
				and distance > .85
				and bot.mobile()
			):
				bot.stride = .61
			elif bot.technique == Punch.STEP_JAB and distance > .96 and error < .22:
				bot.stride = .85
		elif (bot.dynamics.reaction and bot.link_intent and bot.technique == Punch.UPPERCUT
				and bot.strike_time - bot.release_time > .20 and combo.active
				and combo.step + 1 < combo.plan.moves.size() and bot.dynamics.can_link(bot)
				and linked_hook_hand(bot, combo.plan.moves[combo.step + 1]) == bot.lead_hand
				and distance > B.ATTACK_DISTANCE and distance < B.ATTACK_DISTANCE + .24
				and error < .42 and Rig.Motion.space(bot, Vector2.RIGHT)):
			# The shot to the ribs has landed and the glove is coming home. Load
			# the approach without starting the next attack or extending reach.
			bot.stride = .84
		elif bot.technique == Punch.CHECK_HOOK and bot.mobile():
			# Turn off the opponent's line after the short counter, if there
			# is room for the trailing foot. A miss still commits to the exit.
			var side := 1. if bot.hand == "R" else -1.
			if Rig.Motion.space(bot, Vector2(-.2, side).normalized()):
				if (
					not bot.committed
					and Rig.Motion.supported(bot)
					and not bot.yielding
					and bot.stagger <= 0.
				):
					bot.committed = true
					var exit_speed := 1.22 if bot.hand != bot.lead_hand else 1.1
					Rig.Motion.push(bot, Vector2(-.2, side).normalized(), exit_speed * bot.step_rate, 0.)
				bot.sidestep = 1.05 * side
				bot.stride = -.23
		elif (
			exiting
			and not bot.kicking
			and bot.strike_time - bot.release_time > .14
			and not bot.low_target
		):
			circle(bot, other, distance, dt)
		return
	# Replant and face the opponent before chasing past their shoulder.
	if error > .49 and distance > .84:
		bot.stride = -.25 if distance < 1.10 else 0.
		bot.sidestep = 0.
		bot.guarding = false
		return
	var lead := next_hand if bot.working("Arm" + next_hand) else ("L" if next_hand == "R" else "R")
	if bot.stamina < bot.attack_cost(lead):
		resting = true
	if bot.stamina >= program.style.resume_at(B.RESUME_STAMINA):
		resting = false
	# Once the outgoing arm has lost its hit window, release the cover. The
	# response still has to win the chip priority and the physical readiness test.
	var opening := other.counter_window > 0. and not other.can_hit()
	if defended and opening:
		guard_time = 0.
		exit_time = 0.
		wait_time = minf(wait_time, .05)
		if bot.stamina >= bot.attack_cost(lead) + B.OVERHEAT:
			resting = false
		defended = false
	if not other.attacking and not opening:
		defended = false
	# Let a close-range rule work before automatically clearing a clinch.
	if distance < .79 or bot.yielding or other.unbalanced_air:
		clear_time = .30
	# Yielding during a wide slip is not a clinch. Once a sole is loaded
	# again, let the chip evaluate the opening before it expires.
	elif clear_time > 0. and opening and not bot.evading and bot.feet.dodge_step \
			and bot.feet.cooldown > 0. and distance >= B.RETREAT_DISTANCE \
			and (bot.foot_down(bot.forward_foot) or bot.foot_down(bot.rear_foot)):
		clear_time = 0.
		bot.stride = 0.
		bot.sidestep = 0.
	if clear_time > 0.0:
		clear_time = maxf(0.0, clear_time - dt)
		bot.guarding = guard_time > 0. and bot.can_guard()
		bot.stride = -.96 if distance < 1.08 else 0.
		bot.sidestep = direction * .75
		if (bot.guarding or bot.evading or bot.yielding or other.unbalanced_air
				or reaction > 0. or distance < .60 or combo.active):
			return

	bot.guarding = guard_time > 0 and bot.can_guard()
	if bot.evading:
		bot.stride = 0
		bot.sidestep = 0
		return
	if bot.stagger > .12 and bot.shock > .20 and not bot.guarding:
		# Catch a heavy, clean blow on a retreating step.
		bot.stride = -.84
		bot.sidestep *= .42
		return
	if bot.guarding:
		bot.stride = 0
		bot.sidestep *= .70
		return
	if bait_exit and clear_time <= 0.:
		bait_exit = false
		if not Program.at_ropes(bot):
			if burst(bot, Action.BOUNCE):
				return
			exit_time = .48
	if exit_time > 0 and clear_time <= 0.:
		exit_time = maxf(0, exit_time - dt)
		if distance < 1.29 and not other.attacking and not opening:
			bot.stride = -.48 if absf(bot.sidestep) > .5 else -.80
			return
	if reaction > 0:
		# Ease off a long approach while the lead boot can still shorten
		# its arc. Keep the normal decision cadence and finish short steps.
		# A rival whose boot is already descending will soon have a base
		# for a counter. Brake earlier, leaving space for the rear elbow.
		var settling := bot.dynamics.reaction != null and (other.feet.swing == 0 or other.feet.phase >= .50)
		if (bot.stride > .50 and combo.active and combo.follow_until >= 0.
				and bot.feet.swing * bot.foot_split > 0. and bot.feet.phase >= (.30 if settling else .36)
				and distance < B.ATTACK_DISTANCE + (.05 if settling else .015) and bot.hand == bot.lead_hand
				and combo.step + 1 < combo.plan.moves.size()
				and linked_hook_hand(bot, combo.plan.moves[combo.step + 1]) != ""):
			bot.stride = 0.
		return
	reaction = rng.randf_range(B.REACTION_MIN, B.REACTION_MAX) + throttle
	if bot.turbo_active():
		reaction -= Rig.Rack.TURBO_ADVANCE
	var ready := (
		not resting
		and wait_time <= 0
		and bot.stagger <= 0
		and error <= 0.36
		and bot.planted()
		and bot.pelvis.basis.y.y > 0.95
	)
	var index := program.choose(bot, other, distance, ready, timers, cpu.samples)
	if clear_time > 0.:
		# Ordinary punches still require the normal minimum reach.
		if index < 0 or program.slots[index].action not in [
			Action.COVER_HIGH, Action.COVER_LOW, Action.BLOCK,
			Action.HEADBUTT, Action.HOOK, Action.UPPERCUT, Action.RIBS
		]:
			return
		clear_time = 0.
		bot.sidestep = 0.
	if combo.active:
		var source := combo.source
		var origin: Dictionary = program.slots[source]
		if index >= 0 and program.slots[index].priority > origin.priority:
			combo.stop("Приоритет другой карточки")
		elif combo.step + 1 == combo.plan.moves.size() or combo.elapsed < .22:
			return
		else:
			var move: int = combo.plan.moves[combo.step + 1]
			if move in Program.ATTACKS and not ready and not resting:
				# Keep physical recovery and the normal reaction delay.
				if wait_time > 0. or combo.elapsed < 1.25:
					return
			if combo.after_counter() and combo.recovering:
				bot.stride = 0.
				bot.sidestep = 0.
				return
			var hook_hand := linked_hook_hand(bot, move) if ready else ""
			var lead_after_ribs := hook_hand == bot.lead_hand
			if (hook_hand != "" and not lead_after_ribs and distance <= B.ATTACK_DISTANCE
					and not rear_hook_support(bot, distance)):
				bot.stride = 0.
				return
			var margin := hook_margin(bot, other) if lead_after_ribs else 0.
			var close_first := lead_after_ribs and distance + margin > B.ATTACK_DISTANCE
			if combo.after_counter() and ready and move in [Action.ADAPT, Action.BODY, Action.HEAD,
					Action.JAB, Action.CROSS, Action.HOOK, Action.RIBS, Action.UPPERCUT]:
				# Keep the requested technique. A retreating target may need a
				# short correction before committing the second shoulder.
				var line := bot.counter_line(other, distance)
				margin = maxf(margin, clampf(line.x - distance, 0., .12))
				close_first = distance + margin > B.ATTACK_DISTANCE
				if absf(line.y) > .32:
					bot.stride = 0.
					bot.sidestep = 0.
					return
			if not close_first and program.can_execute(move, bot, other, distance, ready):
				var follow := combo.after_counter()
				combo.advance()
				if cpu.trace:
					cpu.trace.record(self, bot, other, distance, ready, source, true)
				perform(bot, other, distance, source, move)
				if follow and bot.attacking:
					bot.dynamics.counter_follow = true
				return
			# Retain a requested reply only while this particular opening lasts.
			# A missed opportunity must not turn into a delayed attack.
			if move == Action.COUNTER and ready and opening and bot.mobile() \
					and distance >= B.RETREAT_DISTANCE and distance <= B.ATTACK_DISTANCE + .24:
				bot.sidestep = 0.
				bot.stride = 0.
				if distance > B.ATTACK_DISTANCE and error < .22 and other.counter_window > .14:
					bot.stride = clampf((distance - 1.) * 3., .35, .85)
				return
			if combo.after_counter() and bot.outcome == Rig.Outcome.MISSED and distance > B.ATTACK_DISTANCE + .12:
				bot.stride = 0.
				combo.stop("Цель ушла после промаха")
				return
			if ready and bot.mobile() and combo.may_close(move, distance, margin):
				if lead_after_ribs:
					bot.stride = 1.10
				else:
					advance(bot, distance)
				return
			if lead_after_ribs and combo.follow_until >= 0.:
				bot.stride = 0.
			combo.stop("Недоступно · " + Program.ACTIONS[move])
			if index == source:
				return
	if ready and index >= 0 and try_trick(bot, other, distance, program.slots[index]):
		return
	if cpu.trace:
		cpu.trace.record(self, bot, other, distance, ready, index)
	if index >= 0:
		var row: Dictionary = program.slots[index]
		activations[index] += 1
		cpu.activate(index)
		timers[index] = row.cooldown * .1
		if row.combo:
			combo.start(index, program.combos[row.combo - 1], bot)
		perform(bot, other, distance, index, row.action)
		return
	# Without a matching module the chassis only manages range and stamina.
	if bot.boxing.gait == Stance.OUT and distance < 1.08 and not Program.at_ropes(bot):
		bot.stride = -.83
	elif distance < .89 or (resting and distance < B.CHIP_REST_RANGE):
		bot.stride = -0.75
	elif resting:
		bot.stride = 0
	elif distance > .99:
		advance(bot, distance)
	elif error > 0.32:
		bot.stride = -0.55
	else:
		bot.stride = 0


# Re-evaluate the card after recovery. No guaranteed follow-up or forced block.
func try_trick(bot: Rig, other: Rig, distance: float, row: Dictionary) -> bool:
	var mode := bot.boxing.trick
	if (
		not mode
		or trick_delay > 0.
		or row.combo
		or combo.active
		or other.attacking
		or other.running
	):
		return false
	if (
		distance < .89
		or distance > B.ATTACK_DISTANCE
		or bot.stamina < 48.
		or other.counter_window > 0.
	):
		return false
	if (
		row.action not in AIMS
		and (
			row.action
			not in [
				Action.JAB, Action.CROSS, Action.HOOK, Action.UPPERCUT, Action.OVERHAND, Action.RIBS
			]
		)
	):
		return false
	if mode == Stance.MIX:
		mode = 1 + tricks % 3
	if mode == Stance.BAIT and (not bot.mobile() or Program.at_ropes(bot)):
		return false
	var high := mode != Stance.BODY
	bot.begin_attack(
		high,
		false,
		bot.lead_hand,
		other.get_node("Head") if high else other.torso,
		Punch.STRAIGHT,
		mode
	)
	if not bot.attacking:
		return false
	tricks += 1
	trick_delay = 4.
	bot.stride = 0.
	bot.sidestep = 0.
	return true


func perform(bot: Rig, other: Rig, distance: float, index: int, action: int) -> void:
	source_slot = index
	active_slot = index
	active_action = action
	displayed_for = .65
	bot.stride = 0
	match action:
		Action.DASH, Action.CUT, Action.BOUNCE:
			if not burst(bot, action):
				combo.stop("Рывок недоступен")
		Action.BLOCK, Action.COVER_HIGH, Action.COVER_LOW:
			# Mobile frames can turn an adaptive block into an early step off line.
			# Explicit high/low covers always keep the position chosen by the player.
			if (
				action == Action.BLOCK
				and bot.step_rate > 1.04
				and (
					other.total_mass > bot.total_mass * 1.12
					or other.kicking
					or Punch.charge(other.technique)
					or (
						other.technique
						in [Punch.HOOK, Punch.OVERHAND, Punch.LARIAT, Punch.SUPERMAN]
					)
					or other.hand == "L"
				)
				and other.attacking
				and other.extension < .40
				and bot.stamina >= 38.
			):
				var escape := (
					Action.CUT
					if other.kicking or Punch.charge(other.technique) or Program.at_ropes(bot)
					else Action.BOUNCE
				)
				if burst(bot, escape):
					return
			bot.high_guard = action == Action.COVER_HIGH
			if action == Action.BLOCK:
				# Predict the level from the last exchange. A basic guard has no
				# access to the opponent's intended target before commitment.
				bot.high_guard = last_high or bot.hp.Head < bot.capacity.Head * B.CHIP_WEAK_HP
			guard_time = B.GUARD_TIME
			bot.guarding = true
			blocks += 1
			defended = other.attacking
			if action == Action.BLOCK and bot.stamina > 52. and not Program.at_ropes(bot):
				evade_high(bot, other)
		Action.SLIP:
			slip(bot, other)
			defended = bot.evading
		Action.LEFT, Action.RIGHT:
			escape_time = 0.
			direction = -1. if action == Action.LEFT else 1.
			orbit_time = .69
			orbit_delay = 1.12
			circle(bot, other, distance, 0.)
			flanks += 1
		Action.BACK:
			defended = other.attacking
			evade_high(bot, other)
			bot.stride = -0.75
		Action.CLOSE:
			advance(bot, distance)
		Action.REST:
			resting = true
			if distance < B.CHIP_REST_RANGE:
				bot.stride = -0.75
		_:
			strike(bot, other, action)
	if action in Program.ATTACKS and entry < 0 and not bot.attacking:
		combo.stop("Удар сорван")


func linked_hook_hand(bot: Rig, move: int) -> String:
	if (move != Action.HOOK or combo.plan.moves[combo.step] != Action.RIBS
			or bot.outcome != Rig.Outcome.LANDED or not bot.mobile()):
		return ""
	var side := program.stance.hand_for(move, bot.lead_hand, next_hand)
	return side if side != bot.hand and bot.working("Arm" + side) else ""


# With the trailing boot still swinging, let the lead leg brake
# the approach before adding the rear shoulder rotation.
func rear_hook_support(bot: Rig, distance: float) -> bool:
	# The rig stores the right boot in forward_foot even in a left stance.
	var right_lead := bot.foot_split >= 0.
	var front := bot.forward_foot if right_lead else bot.rear_foot
	var back := bot.rear_foot if right_lead else bot.forward_foot
	if bot.feet.swing == (1 if right_lead else -1) or not bot.foot_down(front):
		return false
	var forward := bot.pelvis.global_basis.x.slide(Vector3.UP).normalized()
	var travel := maxf(0., bot.chassis_velocity().dot(forward)) * .14
	return bot.foot_down(back) or distance - travel >= 1.


# Reserve room for the arc until the next decision. Closing speed
# can use up this margin, but never extend the chip's legal range.
func hook_margin(bot: Rig, other: Rig) -> float:
	var gap := other.pelvis.global_position - bot.pelvis.global_position
	var relative := other.chassis_velocity() - bot.chassis_velocity()
	var separating := relative.dot(gap.slide(Vector3.UP).normalized())
	# Broader shoulders put more of the lead arm across the body.
	var broad := smoothstep(.32, .345, bot.kit.shoulder_span()) if bot.kit else 0.
	var margin := lerpf(.09, .14, broad)
	# Don't spend the entire closing motion on a lead hook until the
	# weight has arrived over the lead boot.
	var credit := .035 if bot.dynamics.reaction and bot.feet.swing * bot.foot_split > 0. else .07
	return maxf(0., margin + clampf(separating * .14, -credit, .08))


func advance(bot: Rig, distance: float) -> void:
	# Account for the remaining travel of the current step before closing.
	var closing := bot.pelvis.linear_velocity.dot(bot.pelvis.global_basis.x)
	var target := .944
	match bot.boxing.gait:
		Stance.PRESS:
			target = .87
		Stance.CIRCLE:
			target = .98
		Stance.OUT:
			target = 1.04
	var gap := distance - target - maxf(0., closing) * .23
	bot.stride = clampf(gap * 3.4, .45, 1.14) if gap > .042 else 0.
	if (
		bot.step_rate > 1.04
		and pursuit > .40
		and gap > .56
		and gap < 1.04
		and bot.stamina > 60.
		and bot.tracking_error < .20
		and not resting
	):
		if burst(bot, Action.DASH):
			return
	if pursuit > .55 and gap > .08:
		bot.stride = maxf(bot.stride, .95)


# Choose the mechanical path independently of the chip's target. Keep a second
# shot compact at close range and use the lead foot to bridge a long entry.
func choose_technique(
	target: int, side: String, distance: float, high: bool, low: bool, front := "R"
) -> int:
	match target:
		Action.LARIAT:
			return Punch.LARIAT
		Action.SUPERMAN:
			return Punch.SUPERMAN
		Action.KNEE:
			return Punch.KNEE
		Action.LOW_KICK:
			return Punch.LOW_KICK
		Action.FLYING_KICK:
			return Punch.FLYING_KICK
		Action.KICK:
			return Punch.KICK
		Action.RUSH:
			return Punch.RUSH
		Action.RETREAT:
			return Punch.RETREAT
		Action.HEADBUTT:
			return Punch.HEADBUTT
		Action.RAM:
			return Punch.RAM
		Action.COUNTER:
			return Punch.STEP_JAB if side == front and distance > 1.02 else Punch.STRAIGHT
		Action.JAB:
			return Punch.STEP_JAB if distance > 1.025 else Punch.STRAIGHT
		Action.CROSS:
			return Punch.STRAIGHT
		Action.RIBS:
			return Punch.UPPERCUT
		Action.CHECK_HOOK:
			return Punch.CHECK_HOOK
		Action.HOOK:
			return Punch.HOOK
		Action.UPPERCUT:
			return Punch.UPPERCUT
		Action.OVERHAND:
			return Punch.OVERHAND
	if low:
		return Punch.STRAIGHT
	if side == front and distance > 1.025 and previous_technique != Punch.STEP_JAB:
		return Punch.STEP_JAB
	var roll := rng.randf()
	if distance < 1.04:
		if high and previous_technique != Punch.HOOK and roll < (.52 if combinations > 0 else .34):
			return Punch.HOOK
		if previous_technique != Punch.UPPERCUT and roll < .65:
			return Punch.UPPERCUT
	if high and previous_technique != Punch.OVERHAND and (roll > .74 or distance >= 1.04):
		return Punch.OVERHAND
	return Punch.STRAIGHT


func strike(bot: Rig, other: Rig, target := Action.ADAPT) -> void:
	if target in Program.RUNS or target == Action.HEADBUTT:
		entry = target
		entry_origin = bot.pelvis.global_position
		entry_time = 0.
		bot.running = true
		# Keep the approach cue for chip reactions. Only a ram uses the sprint cycle.
		bot.short_entry = target != Action.RAM
		bot.bracing_entry = false
		bot.guarding = false
		bot.sidestep = 0.
		bot.stride = .82 if entry == Action.HEADBUTT else 1.48
		if target in Program.RUNS:
			bot.spend(B.RUN_COST)
		return
	launch(bot, other, target)


func rush_high(other: Rig) -> bool:
	return not last_aim_high and not (other.guarding and other.high_guard)


func launch(bot: Rig, other: Rig, target: int) -> void:
	var gap := other.pelvis.global_position - bot.pelvis.global_position
	var distance := gap.slide(Vector3.UP).length()
	var side := next_hand
	var lane := bot.counter_line(other, distance) if target == Action.COUNTER else Vector2(distance, 0.)
	if absf(lane.y) > .12:
		side = "R" if lane.y > 0. else "L"
	# Meet a retreating opponent with the lead step. Explicit hand orders still win.
	if (
		target == Action.RETREAT
		or (target == Action.COUNTER and (lane.x > 1.02 or last_aim_high or bot.stamina < 55.))
	):
		side = bot.lead_hand
	side = program.stance.hand_for(target, bot.lead_hand, side)
	if target == Action.RUSH and bot.attack_cost(side) > bot.stamina - B.OVERHEAT:
		side = "R" if side == "L" else "L"
	if target in [Action.JAB, Action.CROSS]:
		side = bot.lead_hand if target == Action.JAB else Program.Stance.other(bot.lead_hand)
		if not bot.working("Arm" + side) or bot.stamina < bot.attack_cost(side):
			return
	if not bot.working("Arm" + side):
		side = "R" if side == "L" else "L"
	if not bot.working("Arm" + side) and target not in Program.LEGS and target != Action.HEADBUTT:
		return
	# Favour a vulnerable target. A high guard leaves the legs exposed.
	if target in Program.LEGS or target == Action.RAM:
		side = "R"
	if target == Action.ADAPT:
		target = AIMS[program.style.values[Style.AIM]]
	var low := target == Action.LEGS
	var high := (
		target
		in [
			Action.HEAD,
			Action.LARIAT,
			Action.SUPERMAN,
			Action.HOOK,
			Action.CHECK_HOOK,
			Action.UPPERCUT,
			Action.OVERHAND,
			Action.JAB,
			Action.CROSS,
			Action.COUNTER,
			Action.RUSH,
			Action.RETREAT,
			Action.HEADBUTT
		]
	)
	if target == Action.ADAPT:
		low = (other.guarding and other.high_guard) or rng.randf() < 0.12
		high = (
			not low
			and (
				program.readout.integrity.Head < 100. * B.CHIP_WEAK_HP
				or (
					program.readout.integrity.Torso > 25
					and rng.randf() < (0.21 if last_aim_high else 0.72)
				)
			)
		)
		# Once their cover drops, switch levels after a blocked punch.
		# A free rear hand can go straight to the newly exposed visor.
		if bot.outcome == Rig.Outcome.BLOCKED and not other.guarding:
			low = false
			high = not last_aim_high
			if high and side != bot.lead_hand:
				target = Action.CROSS
		# Prefer a damaged exposed area over the random change of level.
		if other.guarding and not other.high_guard:
			high = true
			low = false
		elif (
			not other.guarding
			and absi(program.readout.integrity.Torso - program.readout.integrity.Head) > 20
		):
			high = program.readout.integrity.Head < program.readout.integrity.Torso
			low = false
	# After missing a moving target, let an adaptive chip find the range
	# with a compact straight to the larger chest. Keep explicit orders.
	var range_finder := (
		target == Action.ADAPT
		and bot.outcome == Rig.Outcome.MISSED
		and not other.guarding
		and not low
	)
	if range_finder:
		high = false
	if target == Action.RUSH:
		high = rush_high(other)
	if target == Action.COUNTER:
		counters += 1
		high = not last_aim_high or program.readout.integrity.Head < 40
		if other.guarding:
			high = not other.high_guard
		elif other.outcome == Rig.Outcome.BLOCKED and program.readout.integrity.Head >= 40:
			high = not last_high
	last_aim_high = high
	var mark: RigidBody3D = other.torso
	if high:
		mark = other.get_node("Head")
	elif low or target == Action.LOW_KICK:
		mark = other.get_node("ThighR" if program.readout.integrity.LegR > 0 else "ThighL")
	var kind := choose_technique(target, side, lane.x, high, low, bot.lead_hand)
	if range_finder:
		kind = Punch.STEP_JAB if side == bot.lead_hand and distance > .98 else Punch.STRAIGHT
	# A high counter in the pocket can finish outside the return line.
	if (
		target == Action.COUNTER
		and high
		and bot.mobile()
		and lane.x >= .80
		and lane.x <= .96
		and previous_technique != Punch.CHECK_HOOK
	):
		kind = Punch.CHECK_HOOK
	bot.sidestep = 0.
	bot.stride = .85 if kind == Punch.STEP_JAB else 0.
	if kind == Punch.RETREAT:
		bot.stride = bot.retreat_stride(0.)
	elif kind == Punch.RUSH or Punch.charge(kind):
		bot.stride = 1.
	defended = false
	bot.begin_attack(high, low, side, mark, kind)
	if not bot.attacking:
		combo.stop("Удар сорван")
		bot.stride = 0.
		wait_time = .24
		return
	previous_technique = kind
	next_hand = "R" if side == "L" else "L"
	strikes += 1
	stats.launch(source_slot, combo.active and combo.step > 0)
	combinations += 1
	exiting = (
		combinations >= program.style.series_limit()
		or bot.stamina < bot.attack_cost(next_hand)
		or low
		or Punch.charge(kind)
		or kind == Punch.RETREAT
		or Punch.uses_leg(kind)
		or Punch.jumping(kind)
	)
	if not exiting and not combo.active:
		exiting = rng.randf() < (.14 if combinations == 1 else .66)
	# Preparation only. The chip still has to authorize the next move.
	bot.link_intent = not exiting and not combo.active
	if combo.active and combo.step + 1 < combo.plan.moves.size() and bot.stamina >= combo.plan.reserve:
		var following: int = combo.plan.moves[combo.step + 1]
		if kind == Punch.HOOK and following in [Action.BODY, Action.RIBS]:
			bot.dynamics.prepare_level(bot.torso.global_position.y, other.torso.global_position.y)
		bot.link_intent = following in [
			Action.JAB, Action.CROSS, Action.BODY, Action.HEAD, Action.ADAPT, Action.RIBS,
			Action.HOOK, Action.UPPERCUT, Action.OVERHAND, Action.BLOCK, Action.COVER_HIGH, Action.COVER_LOW
		]
	if exiting:
		next_hand = opening_hand(next_hand)
		combinations = 0
		exit_time = rng.randf_range(.34, .62)
		wait_time = rng.randf_range(1.27, 1.61)
		orbit_time = 0.
		orbit_delay = 0.
	else:
		wait_time = rng.randf_range(.52, .72)
