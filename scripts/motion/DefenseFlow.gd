# Last layer before the motors. Carry actual joint angles across changes of
# intent, including reversals while the previous transition is still moving.
extends RefCounted

enum { OPEN, COVER, SLIP, REPLY }
var state := OPEN
var remaining := 0.
var age := 0.
var start := {}
var bends := {}
var mask := {}
var reply_hand := ""


func reset() -> void:
	state = OPEN
	age = 0.
	remaining = 0.
	reply_hand = ""
	start.clear()
	bends.clear()
	mask.clear()


func capture(bot, next: int) -> void:
	state = next
	age = 0.
	start.clear()
	bends.clear()
	mask.clear()
	reply_hand = bot.hand if next == REPLY else ""
	for side in bot.shoulders:
		var arm := StringName("Arm" + side)
		if not bot.working(arm):
			continue
		var upper: Basis = bot.get_node(String(arm)).basis
		var lower: Basis = bot.get_node("Fore" + side).basis
		start[arm] = bot.torso.basis.inverse() * upper
		bends[side] = (upper.inverse() * lower).get_euler().z
	if next == SLIP or next == REPLY:
		start[&"Torso"] = bot.pelvis.basis.inverse() * bot.torso.basis


func advance(bot, dt: float) -> void:
	if not bot.live or not bot.kit or not bot.upright() or bot.running \
			or bot.stagger > 0. or bot.motion.active or bot.gesture.weight > 0. \
			or (bot.attacking and (bot.kicking or bot.feint or bot.interrupted \
			or bot.Punch.charge(bot.technique) or bot.Punch.uses_head(bot.technique))):
		reset()
		return
	# A wide slip can briefly unload both feet. Drop all joint targets
	# while the motors yield, but keep counting down the reply window.
	if bot.yielding:
		var window := .22 if bot.evading else move_toward(remaining, 0., dt)
		reset()
		remaining = window
		return
	var next := OPEN
	if bot.attacking:
		if state == REPLY or remaining > 0. or bot.dynamics.link > 0. or bot.dynamics.counter_follow:
			next = REPLY
		else:
			reset()
			return
	elif bot.guarding:
		next = COVER
	elif bot.evading:
		next = SLIP
	if next in [COVER, SLIP]:
		remaining = .22
	else:
		remaining = move_toward(remaining, 0., dt)
	if next != state or (next == REPLY and reply_hand != bot.hand):
		capture(bot, next)
	if state == REPLY:
		remaining = 0.
		# The spare glove closes toward the cheek while the other shoulder
		# drives. Ease out with the actual recovery, including a missed punch.
		var weight := .64 * (1. - smoothstep(.08, .27, bot.strike_time - bot.release_time)) \
				if bot.release_time >= 0. else .64
		cover_cheek(bot, "L" if reply_hand == "R" else "R", weight)
	elif state == SLIP:
		cover_cheek(bot, "R" if bot.feet.slip > 0. else "L", .72 * absf(bot.feet.slip))
	elif state == OPEN and bot.dynamics.counter_recovery:
		# Keep the free glove up while the striking elbow folds back.
		# A missed or stopped counter has no contact-driven link pose.
		var weight := 1. - smoothstep(.16, .40, age)
		cover_cheek(bot, "L" if bot.hand == "R" else "R", .62 * weight)
		if bot.outcome != bot.Outcome.LANDED:
			cover_cheek(bot, bot.hand, .45 * weight * smoothstep(.02, .12, age))
	if start.is_empty():
		age = minf(age + dt, .40)
		return
	# Allow the torso to lead and the elbows to finish folding afterwards.
	mask[&"Torso"] = 1. - smoothstep(0., .055, age)
	for side in bends:
		var arm := StringName("Arm" + side)
		var fore := StringName("Fore" + side)
		if not bot.working(arm) or (side == bot.hand and bot.brace_time_left > 0.):
			mask[arm] = 0.
			continue
		var duration := .105 if state == OPEN else .078
		if side == reply_hand:
			duration = .045
		mask[arm] = 1. - smoothstep(0., duration, age)
		var bend: float = bot.targets[fore] - bot.targets[arm]
		bot.targets[fore] = bot.targets[arm] + lerpf(bends[side], bend, smoothstep(0., duration + .018, age))
	bot.mixer.push(start, mask, 1.)
	age += dt
	if age >= .13:
		# PoseMixer references the dictionaries until the next physics tick.
		start = {}


func cover_cheek(bot, side: String, weight: float) -> void:
	var arm := StringName("Arm" + side)
	if weight <= 0. or not bot.working(arm):
		return
	var fore := StringName("Fore" + side)
	var width := smoothstep(.32, .345, bot.kit.shoulder_span())
	var goal: Vector3 = bot.high_cover(width, side == bot.lead_hand)
	bot.targets[arm] = lerpf(bot.targets[arm], goal.x, weight)
	bot.targets[fore] = lerpf(bot.targets[fore], goal.y, weight)
	bot.line[side] = lerpf(bot.line[side], goal.z if side == "R" else -goal.z, weight)
