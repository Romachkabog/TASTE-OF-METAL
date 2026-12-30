extends RefCounted

const P = preload("res://scripts/ChipProgram.gd")
const Rig = P.Rig

var source := -1
var plan: Dictionary = {}
var step := 0
var finished := ""
var elapsed := 0.
var follow_until := -1.
var working_mask := 0
var reply_open := false
var supported_time := 0.
var unstable_time := 0.
var recovering := false
var active: bool:
	get:
		return source >= 0


func limbs(bot: Rig) -> int:
	var result := 0
	for part in [&"ArmL", &"ArmR", &"LegL", &"LegR"]:
		result = result * 2 + int(bot.working(part))
	return result


func reset_step() -> void:
	elapsed = 0.
	follow_until = -1.
	reply_open = false
	supported_time = 0.
	unstable_time = 0.
	recovering = false


func start(index: int, sequence: Dictionary, bot: Rig) -> void:
	source = index
	plan = sequence
	step = 0
	reset_step()
	finished = ""
	working_mask = limbs(bot)


func stop(reason: String) -> void:
	if active:
		finished = reason
		source = -1


func advance() -> int:
	reset_step()
	step += 1
	return plan.moves[step]


func preparing_counter() -> bool:
	return active and step + 1 < plan.moves.size() and plan.moves[step + 1] == P.Action.COUNTER


func after_counter() -> bool:
	return active and plan.moves[step] == P.Action.COUNTER and step + 1 < plan.moves.size() \
			and plan.moves[step + 1] in P.ATTACKS


# Count consecutive loaded ticks after the arm has returned. A miss needs
# time to arrest the swing. A clean contact can transfer directly.
func recover_counter(bot: Rig, dt: float) -> void:
	var supported := not bot.yielding and bot.stagger <= 0. and bot.pelvis.basis.y.y > .95 \
			and (bot.foot_down(bot.forward_foot) or bot.foot_down(bot.rear_foot))
	if not supported:
		supported_time = 0.
		unstable_time += dt
		recovering = true
		if unstable_time >= .35:
			stop("Потеря опоры после ответа")
		return
	unstable_time = 0.
	supported_time += dt
	match bot.outcome:
		Rig.Outcome.LANDED:
			recovering = false
		Rig.Outcome.BLOCKED:
			recovering = supported_time < .06
		Rig.Outcome.MISSED:
			recovering = supported_time < .12
		_:
			stop("Ответ сорван")


func update(bot: Rig, foe: Rig, dt: float, approaching: bool) -> void:
	if not active:
		return
	elapsed += dt
	if preparing_counter() and plan.moves[step] in P.DEFENSE:
		if foe.counter_window > 0.:
			reply_open = true
		elif reply_open:
			bot.stride = 0.
			stop("Окно ответа закрылось")
			return
	if not bot.upright() or not foe.upright():
		stop("Падение")
	elif limbs(bot) != working_mask:
		stop("Отказ или потеря детали")
	elif elapsed > 3.5:
		stop("Истекло время шага")
	elif approaching or bot.attacking or bot.motion.active or bot.evading:
		return
	elif plan.moves[step] in P.ATTACKS and plan.block and bot.outcome == Rig.Outcome.BLOCKED:
		stop("Удар в блок")
	elif plan.moves[step] in P.ATTACKS and plan.miss and bot.outcome == Rig.Outcome.MISSED:
		stop("Промах")
	elif step + 1 == plan.moves.size() and elapsed >= .25:
		stop("Серия завершена")
	elif step + 1 < plan.moves.size() and bot.stamina < plan.reserve:
		stop("Недостаточно стамины")
	elif after_counter():
		recover_counter(bot, dt)


# One short pursuit window. Never increase reach or move a body directly.
func may_close(move: int, distance: float, margin := 0.) -> bool:
	if (
		move not in P.ATTACKS
		or move in P.RUNS
		or move in P.JUMPS
		or move in [P.Action.HEADBUTT, P.Action.COUNTER, P.Action.RETREAT]
	):
		return false
	var reach := P.B.ATTACK_DISTANCE
	if P.REACH.has(move):
		reach = P.REACH[move].y
	elif move == P.Action.KICK:
		reach = P.B.KICK_RANGE
	if distance + margin <= reach or distance > reach + .36:
		return false
	if follow_until < 0.:
		follow_until = elapsed + .65
	return elapsed < follow_until


func progress() -> String:
	if plan.is_empty():
		return ""
	return (
		"%s   %d/%d   ·   %s"
		% [
			plan.title,
			step + 1,
			plan.moves.size(),
			finished if finished else P.ACTIONS[plan.moves[step]]
		]
	)
