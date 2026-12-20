extends RefCounted

# One observer per running chip. Never serialized or shared with its opponent.
const Rig = preload("res://scripts/ActiveRig.gd")
const Rack = Rig.Rack
const B = Rig.B
const ZONES := [&"Head", &"Torso", &"ArmL", &"ArmR", &"LegL", &"LegR"]
const PERIOD := .30
const FAST := .10

var integrity := {
	&"Head": 100, &"Torso": 100, &"ArmL": 100, &"ArmR": 100, &"LegL": 100, &"LegR": 100
}
var scars := {}
var fault := false
var missing := {}
var heat := 0
var energy := 100
var effort := 100.
var rest_delay := 0.
var previous := 0
var visual_in := 0.
var thermal_in := 0.
var sensor := Rack.EMPTY
var initialized := false


# Charge a motion once on its leading edge. Costs are nominal: the opponent's
# parts, recovery modules and program are not consulted.
func track_effort(bot: Rig, foe: Rig, dt: float) -> void:
	var cues := int(foe.attacking) | (int(foe.running) << 1) | (int(foe.evading) << 2)
	cues |= int(foe.motion.active and not foe.attacking) << 3
	cues |= int(bot.outcome == Rig.Outcome.BLOCKED) << 4
	var edge := cues & ~previous
	previous = cues
	var cost := 0.
	if edge & 1:
		if Rig.Punch.jumping(foe.technique):
			cost += B.LEAP_COST
		elif foe.kicking:
			cost += B.KICK_COST
		elif Rig.Punch.charge(foe.technique):
			cost += B.HEAD_COST
		else:
			cost += B.STRIKE_COST
	if edge & 2:
		cost += B.RUN_COST
	if edge & 4:
		cost += B.DODGE_COST
	if edge & 8:
		cost += B.PUSH_COST
	if edge & 16:
		cost += B.MATCH_BLOCK_COST
	if cost > 0.:
		effort = maxf(0., effort - cost)
		rest_delay = B.DEFENSE_REGEN_DELAY if edge & 12 else B.MATCH_REGEN_DELAY
	elif rest_delay > 0.:
		rest_delay -= dt
	elif not foe.attacking and not foe.guarding:
		effort = minf(100., effort + B.REGEN_RATE * dt)
	# Torso vapour starts below the thermal cutout. Its disappearance also
	# supplies a lower bound, even after several expensive moves.
	if foe.overheated:
		effort = minf(effort, 10.)
	else:
		effort = maxf(effort, B.OVERHEAT)


func observe(bot: Rig, foe: Rig, distance: float, dt: float) -> void:
	sensor = bot.modules.slots[0]
	track_effort(bot, foe, dt)
	visual_in -= dt
	thermal_in -= dt
	if visual_in <= .000001:
		var optics := sensor == Rack.OPTICS
		visual_in += FAST if optics else PERIOD
		var resolution := (5 if optics else 20) if distance <= 1.6 else (10 if optics else 25)
		fault = false
		for zone in ZONES:
			# Same external cues as WearView: persistent scuffs, sparks, smoke,
			# failing lights, and broken or visibly unpowered parts.
			var wear := roundi(foe.wear(zone) * 255.)
			scars[zone] = maxi(scars.get(zone, 0), wear)
			var remaining := 100. - 100. * wear / 255.
			var estimate := snappedf(100. - 100. * scars[zone] / 255., resolution)
			missing[zone] = not foe.working(zone)
			if missing[zone]:
				if foe.faults.has(zone):
					fault = true
				else:
					integrity[zone] = 0
					continue
			# On a repaired part old dents can exaggerate damage. Current
			# effects constrain the estimate to a band, not the exact HP.
			var band := Vector2i(51, 100)
			if remaining <= 15.:
				band = Vector2i(1, 15)
			elif remaining <= 30.:
				band = Vector2i(16, 30)
			elif remaining <= 50.:
				band = Vector2i(31, 50)
			integrity[zone] = clampi(roundi(estimate), band.x, band.y)
	if thermal_in <= .000001:
		var thermal := sensor == Rack.THERMAL
		thermal_in += FAST if thermal else PERIOD
		if thermal:
			# Simulated infrared signals are still quantized and sampled.
			heat = roundi(snappedf(foe.cpu_heat, 5.))
			energy = roundi(snappedf(foe.stamina, 10.))
		else:
			var glow := smoothstep(25., 85., foe.cpu_heat)
			heat = (
				85 if foe.cpu_heat >= 75. else (65 if glow >= .65 else (45 if glow >= .12 else 10))
			)
			energy = roundi(snappedf(effort, 10.))
		if foe.overheated:
			energy = mini(10, energy)
		else:
			energy = maxi(20, energy)
	initialized = true


func report() -> String:
	var mode: String = (
		Rack.NAMES[sensor] if sensor in [Rack.OPTICS, Rack.THERMAL] else "без датчика"
	)
	return (
		"Оценка соперника  ·  %s\nГолова ≈ %d%%   Корпус ≈ %d%%\nРуки Л/П ≈ %d/%d%%   Ноги Л/П ≈ %d/%d%%\nСтамина ≈ %d%%   Нагрев ≈ %d%%\n%s"
		% [
			mode,
			integrity.Head,
			integrity.Torso,
			integrity.ArmL,
			integrity.ArmR,
			integrity.LegL,
			integrity.LegR,
			energy,
			heat,
			"Замечен отказ привода" if fault else "Отказов не замечено"
		]
	)
