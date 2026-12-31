# Between bells the same joint drives carry the robot. The referee owns
# the clock and the corner route, and the garage owns the selected salute.
extends RefCounted

const Phase = preload("res://scripts/Referee.gd").Phase
const Walk = preload("res://scripts/CornerWalk.gd")
const APPROACH := .55
const VISOR := {&"Head": 1.}
const LOW := Vector3(-.12, .68, -.32)
const READY := Vector3(.52, 2.26, -.12)

var entering := false
var phase := Phase.READY
var time := 0.
var weight := 0.
var focus := ""
var fatigue := 0.
var check_arm := 0.
var front := LOW
var rear := LOW
var chest := 0.
var head := 0.
var gaze := 0.
var turn := {&"Head": Basis.IDENTITY}
var salute := 0.
var release := 0.
var held := {}


func advance(bot, ring, dt: float) -> void:
	weight = 0.
	var stage: int = ring.judge.phase
	if phase != stage:
		phase = stage
		time = 0.
		focus = ""
		release = 0.
		salute = 0.
	if phase not in [Phase.INTRO, Phase.RETURNING, Phase.FINISHED] or bot.live or not bot.upright() \
			or bot.attacking or bot.yielding or bot.motion.active or bot.stagger > 0. or bot.brace_time_left > 0.:
		return
	if focus.is_empty():
		# Pick once. Cooling joints must not switch the gaze every tick.
		focus = bot.lead_hand
		var other := "R" if focus == "L" else "L"
		if not bot.working("Arm" + focus) or (bot.working("Arm" + other) and strain(bot, other) > strain(bot, focus)):
			focus = other
		check_arm = clampf(strain(bot, focus), 0., 1.)
		fatigue = maxf(1. - smoothstep(18., 85., bot.stamina), bot.wear(&"Torso"))
	time += dt
	var side := 1. if focus == "R" else -1.
	var beat := time * lerpf(3.2, 2.35, bot.motion_weight()) + (1.72 if bot.opponent else 0.)
	weight = (1. - bot.gesture.weight) * smoothstep(0., .34, time)
	match phase:
		Phase.INTRO:
			opening(bot, ring.judge.intro, beat)
		Phase.RETURNING:
			corner(bot, ring.walk, beat)
		Phase.FINISHED:
			decision(bot, ring.judge.winner, beat)
	gaze *= side
	bot.posture.request += Vector2(.034 * sin(beat), side * .078 * sin(beat - .78)) * weight


func strain(bot, side: String) -> float:
	var heat: Dictionary = bot.thermal.heat
	return bot.wear("Arm" + side) + .005 * maxf(heat["Arm" + side], heat["Fore" + side])


func opening(bot, remaining: float, beat: float) -> void:
	# Enter skips the show immediately. Bring the shoulder back from the
	# last drive targets instead of snapping from a salute to the low guard.
	if salute - bot.gesture.weight > .15:
		held = bot.targets.duplicate()
		held.merge(bot.line)
		release = time
	salute = bot.gesture.weight
	# Stop a step early enough for the trailing sole to catch up even
	# when the presentation is skipped. Never correct a missed mark by warp.
	if entering:
		var travel: float = bot.pelvis.position.x - bot.B.HIP_X
		var brake := lerpf(.28, .23, bot.motion_weight())
		var returning: bool = bot.feet.swing != 0 and not bot.feet.start.is_zero_approx()
		if remaining <= .82 or travel + brake * maxf(0., bot.speed_xz.x) >= APPROACH \
				or (returning and bot.feet.phase >= .54):
			entering = false
		elif bot.mobile() and time >= (.22 if bot.opponent else .09):
			bot.stride = lerpf(.90, 1.02, bot.motion_weight())
	var lift := 1. - smoothstep(.62, 1.51, remaining)
	var wait := .5 + .5 * sin(beat)
	var arc: float = bot.feet.offset.x * (1. if focus == "R" else -1.)
	front = LOW.lerp(READY, .19 + .27 * wait + .45 * lift)
	rear = LOW.lerp(READY, .14 + .15 * (1. - wait) + .68 * lift)
	front += Vector3(1.6, 1.8, 0.) * arc
	rear -= Vector3(1.6, 1.8, 0.) * arc
	chest = .012 - .11 * lift - .05 * absf(arc)
	head = -.04 + .055 * sin(beat + .64) - .08 * lift
	gaze = .17 * sin(beat * .72) * (1. - lift)
	weight *= smoothstep(.23, .79, remaining)


func corner(bot, walk, beat: float) -> void:
	if not walk:
		weight = 0.
		return
	var i := int(bot.opponent)
	var gap: float = (Walk.destination(i) - bot.pelvis.global_position).slide(Vector3.UP).length()
	# Keep the arm swing on the way back. Look down at the more worn
	# gauntlet while braking, then bring it into view during the pivot.
	var settle := 1. - smoothstep(.29, 1.02, gap)
	weight *= bot.relaxed * settle
	var inspect := .58 + .28 * check_arm
	front = LOW.lerp(READY, inspect + .07 * sin(beat))
	rear = LOW + Vector3(-.16, -.20, -.10) * fatigue
	chest = -.09 - .10 * fatigue + .03 * sin(beat)
	head = -.30 - .14 * check_arm + .055 * sin(beat + .7)
	gaze = -.27


func decision(bot, winner: int, beat: float) -> void:
	var won := winner == int(bot.opponent)
	var nod := smoothstep(.16, .82, time) * (1. - smoothstep(1.35, 2.60, time))
	var drop := (1. if winner >= 0 else .50) * nod
	if won:
		front = READY.lerp(LOW, .40 + .18 * sin(beat))
		rear = LOW
		chest = .07
		head = .13 + .045 * sin(beat)
		gaze = .26 * sin(.74 * beat)
	else:
		front = LOW.lerp(READY, .12 + .22 * (1. - drop))
		rear = LOW + Vector3(-.09, -.12, -.18) * drop
		chest = -.075 - .145 * drop - .052 * fatigue
		head = -.06 - .38 * drop + .036 * sin(beat + .48)
		gaze = -.22 * drop


func apply(bot) -> void:
	if weight <= 0.:
		return
	bot.targets.Torso = lerpf(bot.targets.Torso, chest, weight)
	bot.targets.Head = lerpf(bot.targets.Head, head, weight)
	turn[&"Head"] = Basis(Vector3.UP, gaze)
	bot.mixer.push(turn, VISOR, weight, true)
	var carry := 1. - smoothstep(0., .30, time - release) if release > 0. else 0.
	if carry > 0.:
		bot.targets.Torso = lerpf(bot.targets.Torso, held.Torso, carry)
		bot.targets.Head = lerpf(bot.targets.Head, held.Head, carry)
	for side in ["R", "L"]:
		if not bot.working("Arm" + side):
			continue
		var goal := front if side == focus else rear
		var sign_z := 1. if side == "R" else -1.
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		bot.targets[arm] = lerpf(bot.targets[arm], goal.x, weight)
		bot.targets[fore] = lerpf(bot.targets[fore], goal.y, weight)
		bot.line[side] = lerpf(bot.line[side], sign_z * goal.z, weight)
		if carry > 0.:
			bot.targets[arm] = lerpf(bot.targets[arm], held[arm], carry)
			bot.targets[fore] = lerpf(bot.targets[fore], held[fore], carry)
			bot.line[side] = lerpf(bot.line[side], held[side], carry)
