# The first contact gives us a fixed exit line. The opponent can move
# away or rotate without towing the fist along the armour.
extends RefCounted

var active := false
var anchor := Vector3.ZERO
var escape := Vector3.ZERO
var start := 0.
var distance := 0.


func clear() -> void:
	active = false


func capture(bot, direction: Vector3) -> void:
	clear()
	if not bot.kit or bot.feint or not bot.working("Arm" + bot.hand):
		return
	active = true
	anchor = bot.to_local(bot.get_node("Fore" + bot.hand + "/Glove").global_position)
	var axis: Vector3 = (anchor - bot.shoulder_origin()).normalized()
	var normal: Vector3 = bot.global_basis.inverse() * direction
	escape = axis.lerp(normal, .60).normalized()
	start = .028 if bot.high_target and bot.hand == bot.lead_hand else .010
	distance = .24 if bot.high_target else .30


func brace(bot) -> float:
	if not active:
		return 1.
	return 1. - smoothstep(start, start + .035, bot.strike_time - bot.release_time)


func apply(bot) -> void:
	if not active or not bot.attacking or not bot.upright() or not bot.connected \
			or bot.release_time < 0. or bot.yielding or not bot.working("Arm" + bot.hand):
		return
	var pull: float = bot.strike_time - bot.release_time
	var weight := smoothstep(start, start + .051, pull) * (1. - smoothstep(.16, .29, pull))
	if weight <= 0.:
		return
	var withdraw := smoothstep(start, start + .068, pull)
	var path: Vector3 = anchor - bot.shoulder_origin() - escape * distance * withdraw
	var side := 1. if bot.hand == "R" else -1.
	var cover: Vector3 = bot.pelvis.basis * Vector3(.35, .20, -.115 * side)
	path = path.lerp(cover, smoothstep(.072, .165, pull))
	# The underlying jab is already in the shoulder's IK frame. Blend
	# the two paths without switching that frame off during the blend.
	var prior: float = bot.ik_weight
	bot.solve_glove(path.limit_length(bot.B.UPPER_ARM + bot.B.LOWER_ARM - .01), weight)
	bot.ik_weight = maxf(bot.ik_weight, prior)
