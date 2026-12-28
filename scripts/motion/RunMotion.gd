# The elbow follows the shoulder. Keep the final swing through the entry blend.
extends RefCounted

var shoulder := 0.
var elbow := 0.
var enabled := false
var catch := 0.


func reset() -> void:
	enabled = false
	shoulder = 0.
	elbow = 0.
	catch = 0.


func advance(bot, dt: float) -> void:
	if not bot.live or not bot.mobile() or not bot.upright() or bot.attacking or bot.evading \
			or bot.yielding or bot.stagger > 0. or bot.brace_time_left > 0. \
			or bot.short_entry or bot.bracing_entry:
		reset()
		return
	if not bot.running and not bot.motion.active and bot.entry_guard <= 0. \
			and bot.feet.sprint <= 0. and catch == 0.:
		reset()
		return
	enabled = true
	var heavy := smoothstep(78., 160., bot.total_mass)
	var response := lerpf(28., 18., heavy)
	var target: float = bot.feet.pump if bot.running else 0.
	shoulder = lerpf(shoulder, target, 1. - exp(-dt * response))
	elbow = lerpf(elbow, shoulder, 1. - exp(-dt * response * .72))
	var landing := 0.
	if bot.motion.active and bot.motion.kind != bot.Motion.LEAP:
		var phase: float = bot.motion.age / bot.motion.duration
		if phase > .48 and bot.Motion.supported(bot):
			landing = smoothstep(.48, .74, phase) * (1. - smoothstep(.82, 1., phase))
	elif not bot.running and bot.feet.sprint > 0. and bot.Motion.supported(bot):
		landing = -bot.feet.sprint
	catch = lerpf(catch, landing, 1. - exp(-dt * response))
	if absf(catch) < .001 and landing == 0.:
		catch = 0.


func apply(bot) -> void:
	if not enabled or not bot.upright() or bot.attacking or bot.yielding:
		return
	bot.targets.Torso -= .095 * catch
	bot.targets.Head += .065 * catch
	var guard: float = smoothstep(0., 1., bot.entry_guard) * (1. - .55 * smoothstep(1., 1.16, bot.step_rate))
	var burst: bool = bot.motion.active and bot.motion.kind != bot.Motion.LEAP
	if not burst and guard == 0.:
		return
	for side in ["R", "L"]:
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		if not bot.working(arm):
			continue
		var mirror := 1. if side == "R" else -1.
		if burst:
			var phase: float = bot.motion.age / bot.motion.duration
			var axis: Vector2 = bot.motion.axis
			var reach := mirror * (axis.y + .65 * axis.x)
			bot.targets[arm] += reach * .32 * sin(TAU * phase)
			bot.targets[fore] += reach * .26 * sin(TAU * pow(phase, 1.32))
		else:
			var pump: float = bot.feet.pump if bot.running else 0.
			bot.targets[arm] += guard * mirror * (.52 * (pump - shoulder) - .18 * shoulder)
			bot.targets[fore] += guard * mirror * (.72 * (pump - elbow) - .16 * elbow)
		var upper: float = bot.targets[arm]
		bot.targets[fore] = clampf(bot.targets[fore], upper + .025, upper + 2.52)
