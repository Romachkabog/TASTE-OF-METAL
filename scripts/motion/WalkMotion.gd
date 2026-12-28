# Follow the stride that the foot controller actually managed to take.
extends RefCounted

var shoulder := 0.
var elbow := 0.
var bank := 0.
var stop := 0.
var previous := 0.


func reset() -> void:
	shoulder = 0.
	elbow = 0.
	bank = 0.
	stop = 0.
	previous = 0.


func advance(bot, dt: float) -> void:
	if not bot.upright() or not bot.mobile() or bot.attacking or bot.evading or bot.running \
			or bot.yielding or bot.motion.active or bot.stagger > 0. or bot.brace_time_left > 0. \
			or bot.gesture.weight > 0. or bot.swagger > 0.:
		reset()
		return
	var feet = bot.feet
	var heavy := smoothstep(78., 160., bot.total_mass)
	var response := lerpf(19., 12., heavy)
	var along := clampf(-feet.offset.x / bot.B.RETURN_STRIDE, -1.25, 1.25)
	var pace: float = feet.intent.x
	var brake := maxf(0., absf(previous) - absf(pace))
	stop = clampf(stop * exp(-dt * 8.) + signf(previous) * brake, -.8, .8)
	previous = pace
	shoulder = lerpf(shoulder, along, 1. - exp(-dt * response))
	elbow = lerpf(elbow, shoulder, 1. - exp(-dt * response * .60))
	bank = lerpf(bank, -feet.transfer, 1. - exp(-dt * response))
	if bot.guarding:
		return
	var relaxed: float = bot.relaxed
	var mix := lerpf(.25, 1., relaxed)
	bot.posture.request += Vector2(bank * 1.5, .075 * shoulder) * mix


func apply(bot) -> void:
	if bot.guarding or not bot.upright() or (shoulder == 0. and elbow == 0. and stop == 0.):
		return
	var relaxed: float = bot.relaxed
	var mix := lerpf(.24, 1., relaxed)
	bot.targets.Torso -= mix * (.085 * stop + .065 * absf(shoulder - elbow))
	bot.targets.Head -= mix * (.035 * stop + .04 * absf(elbow))
	for side in ["R", "L"]:
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		if not bot.working(arm):
			continue
		var sign_z := 1. if side == "R" else -1.
		bot.targets[arm] += mix * (.14 * sign_z * shoulder + .11 * stop)
		bot.targets[fore] += mix * (.19 * sign_z * elbow + .16 * stop)
