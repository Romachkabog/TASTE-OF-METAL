extends RefCounted

# All costs are percentages of the installed pack. The AI and garage quote
# the maximum, including the cable discount, before committing to a punch.
const START := .58
# Separate from stamina and the CPU module that prevents a drive fault.
const CAPACITY := 12.
const SAFETY := 6.
var reserve := CAPACITY
var budget := 0.
var remaining := 0.
var arms := 0.
var legs := 0.
var trunk := 0.


func begin(price: float) -> float:
	budget = price
	remaining = price * (1. - START)
	return price - remaining


func sample(thermal, joint: StringName, zone: StringName, demand: float, speed: float, hand: String, striking: bool) -> void:
	# Bounded effort estimate from motor command and measured relative speed.
	# Holding against resistance draws current even at zero velocity.
	var effort := clampf(demand / 6., 0., 1.)
	var work := effort * (.65 * effort + minf(speed, 14.))
	# The off hand mostly follows the rotating chest during a strike.
	# Its corrective work heats the motor but is outside the stroke budget.
	if striking and zone in [&"ArmL", &"ArmR"] and zone != StringName("Arm" + hand):
		thermal.sample(joint, work * .14)
		return
	work = thermal.sample(joint, work)
	match zone:
		&"ArmL", &"ArmR":
			arms += work
		&"LegL", &"LegR":
			legs += work
		&"Torso":
			trunk += work


func can_cover() -> bool:
	return reserve > SAFETY


func cover(cost: float) -> void:
	reserve = maxf(SAFETY, reserve - cost) if can_cover() else reserve


func consume(bot, dt: float) -> void:
	var cost := 0.
	if bot.attacking:
		# Footwork and trunk rotation are part of the same capped stroke.
		var work := arms + .5 * trunk + .10 * legs
		cost = minf(remaining, budget * dt * .044 * work)
		remaining -= cost
	elif bot.upright():
		if bot.guarding:
			if bot.overheated:
				cover(dt * (3. + .21 * arms))
				if not can_cover():
					bot.guarding = false
			else:
				cost += dt * (.85 + .21 * arms)
		# Runs, dodges and bursts already have their own launch costs.
		if not (bot.evading or bot.running or bot.motion.active):
			if bot.feet.intent.length_squared() > .001 or bot.feet.swing or bot.stagger > 0.:
				var load: float = bot.total_mass / bot.kit.battery_capacity()
				cost += dt * .32 * (legs + .35 * trunk) * load / bot.support_reserve()
	elif bot.phase == bot.Phase.RISING or bot.protected_fall():
		var support := dt * .14 * (legs + arms + trunk)
		if bot.overheated:
			reserve = maxf(0., reserve - support)
		elif bot.phase == bot.Phase.RISING:
			cost = support
	if cost > 0.:
		bot.stamina = maxf(0., bot.stamina - cost)
		if bot.overheated and not can_cover():
			bot.guarding = false
	arms = 0.
	legs = 0.
	trunk = 0.
