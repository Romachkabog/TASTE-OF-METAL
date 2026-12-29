extends "res://tests/WalkCheck.gd"

const Height = preload("res://scripts/HeightRig.gd")
const DT := 1. / 120.


# Record only what the real meter debits, separately from fixed launch fees.
class Meter extends "res://scripts/DriveEnergy.gd":
	var stroke := 0.
	var other := 0.

	func consume(bot, dt: float) -> void:
		var before: float = bot.stamina
		super(bot, dt)
		if bot.attacking:
			stroke += before - bot.stamina
		else:
			other += before - bot.stamina


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://entry-power-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var normal := await hook("full")
	var hot := await hook("hot")
	check(hot > normal, "Heating did not slow hook")
	await hook("fault")
	await hook("down")
	for interrupt in [false, true]:
		await retreat(interrupt)
	quit(int(failed))


func setup() -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(2)
	ring.loadouts[0].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	ring.rig.position.x = -.35
	ring.rival.position.x = 1.95
	for t in 80:
		await physics_frame
	check(ring.rig.thermal.heat.ArmR == 0., "Heat survived reset")
	ring.judge.phase = Actor.RoundPhase.FIGHT
	ring.rig.energy = Meter.new()
	ring.rig.live = true
	ring.rig.wear_rng.seed = 22


func hook(mode: String) -> int:
	await setup()
	var a: Height = ring.rig
	var meter: Meter = a.energy
	var ai = ring.Brain.new(22)
	ai.strike(a, ring.rival, ring.Program.Action.RUSH)
	for t in 48:
		a.dynamics.observe(a, ring.rival, false, DT)
		await physics_frame
	check(is_equal_approx(100. - a.stamina, Actor.B.RUN_COST), "Run charged twice")
	a.running = false
	a.stride = 0.
	if mode == "down":
		# An early knockdown can cut power before the first heating tick.
		a.thermal.heat.ArmR = 5.
		a.thermal.heat.ForeR = 5.
	if mode == "hot":
		a.thermal.heat.ArmR = 90.
		check(a.motor_rate(&"ArmR") < .8 and a.motor_rate(&"ArmL") == 1., "Heat leaked")
	var before: float = a.stamina
	var price: float = a.attack_cost("R")
	a.begin_attack(true, false, "R", ring.rival.get_node("Head"), Actor.Punch.HOOK)
	check(is_equal_approx(before - a.stamina, price * Actor.DriveEnergy.START), "Launch price")
	if mode == "fault":
		a.failure_time = .055
	var ticks := 0
	var window := false
	for t in 200:
		if t == 3:
			check(a.entry_weight > 0., "Missing entry")
			if mode == "down":
				a.head_impact()
				check(not a.steady_arms() and a.entry_line.is_empty(), "Knockdown retained arm control")
		a.dynamics.observe(a, ring.rival, false, DT)
		await physics_frame
		ticks += 1
		window = window or a.can_hit()
		if not a.attacking:
			break
	var cost: float = before - a.stamina
	print("%s %d ticks cost %.3f/%.3f shoulder %.3f elbow %.3f blend %.3f left %.3f" % [
		mode, ticks, cost, price, a.thermal.heat.ArmR, a.thermal.heat.ForeR, a.entry_weight, a.energy.remaining])
	var stroke := price * Actor.DriveEnergy.START + meter.stroke
	print("Stroke %.3f other %.3f" % [stroke, meter.other])
	check(absf(cost - stroke - meter.other) < .001, "Unaccounted debit " + mode)
	check(not a.attacking and stroke <= price + .001, "Exceeded stroke budget " + mode)
	check(a.entry_weight == 0. and a.entry_pose.is_empty(), "Stale pose " + mode)
	check(a.energy.remaining == 0. and a.energy.budget == 0., "Open stroke budget " + mode)
	check(window == (mode in ["full", "hot"]), "Unexpected hit window " + mode)
	if mode in ["fault", "down"]:
		check(stroke < price and meter.stroke > 0., "Partial charge")
		var heat: float = a.thermal.heat.ArmR
		var elbow: float = a.thermal.heat.ForeR
		check(not a.shoulders.R.get("angular_motor_x/enabled"), "Shoulder still powered")
		for i in 12:
			await physics_frame
		check(a.thermal.heat.ArmR < heat and a.thermal.heat.ForeR < elbow, "Disabled arm still heating")
		check(a.energy.remaining == 0. and not a.can_hit(), "Stroke resumed")
		check(absf(stroke - price * Actor.DriveEnergy.START - meter.stroke) < .001, "Late debit")
		if mode == "fault":
			check(a.faults.has(&"ArmR") and a.working(&"ArmL"), "Fault spread")
			a.restart(&"ArmR")
			check(a.working(&"ArmR") and a.shoulders.R.get("angular_motor_x/enabled"), "Restart failed")
			var charge := a.stamina
			a.begin_attack(true, false, "R", ring.rival.get_node("Head"), Actor.Punch.HOOK)
			check(a.attacking and is_equal_approx(charge - a.stamina + meter.remaining, price),
					"Restart inherited old allowance")
	return ticks


func retreat(interrupt: bool) -> void:
	await setup()
	var a: Actor = ring.rig
	var meter: Meter = a.energy
	var price := a.burst_cost()
	check(a.motion.start(a, Actor.Motion.BACK), "Retreat refused")
	check(is_equal_approx(100. - a.stamina, price), "Wrong launch cost")
	for i in 12:
		if interrupt and i == 3:
			a.stagger = .25
		await physics_frame
	print("back interrupt %s cost %.3f/%.3f released %s" % [
		interrupt, 100. - a.stamina, price, a.motion.released])
	check(absf(100. - a.stamina - price - meter.other) < .001, "Double charge on retreat")
	check(meter.stroke == 0. and (interrupt or meter.other == 0.), "Unexpected drive debit")
	check(a.motion.released != interrupt and a.motion.active != interrupt, "Wrong release")
	check(not interrupt or not a.sprinting.enabled, "Stale retreat")
