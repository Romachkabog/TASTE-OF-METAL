# Relative offsets preserve each kit's stance, lead hand and arm trim.
extends RefCounted

var weight := 0.
var phase := 0.


func reset() -> void:
	weight = 0.
	phase = 0.


func advance(bot, distance: float, dt: float) -> void:
	var range_weight := 1. - smoothstep(1.16, 1.66, distance)
	var strength: float = range_weight * (1. - .45 * bot.dynamics.fatigue)
	weight = move_toward(weight, strength, dt * 4.)
	phase = bot.beat
	if weight <= 0.:
		return
	var side := 1. if bot.lead_hand == "R" else -1.
	# Shoulder turns after the weight shift. The visor counter-rotates in Posture.
	bot.posture.request += weight * Vector2(.019 * sin(phase), side * .045 * sin(phase - .62))


func apply(bot) -> void:
	if weight <= 0. or bot.attacking or bot.guarding or bot.yielding or not bot.upright():
		return
	var dip := .5 - .5 * cos(phase * 2.)
	bot.targets.Torso -= weight * .028 * dip
	bot.targets.Head -= weight * .014 * dip
	for side in ["R", "L"]:
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		if not bot.working(arm):
			continue
		var lead: bool = side == bot.lead_hand
		var delay := .94 if lead else 3.66
		var arc := .19 if lead else .12
		var lift := weight * arc * sin(phase - delay)
		var upper: float = bot.targets[arm] + lift
		var lower: float = bot.targets[fore] + weight * arc * .72 * sin(phase - delay - .37)
		bot.targets[arm] = upper
		bot.targets[fore] = upper + clampf(lower - upper, .025, 2.52)
