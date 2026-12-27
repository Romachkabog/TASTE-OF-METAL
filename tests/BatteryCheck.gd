extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Kit = Rig.Kit
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func trial(model: int) -> void:
	var kit := Kit.new()
	kit.models.fill(model)
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	for tick in 60:
		await physics_frame
	bot.live = true
	bot.wear_rng.seed = 33
	var pack := kit.battery_capacity()
	check(pack == [70., 100., 160.][model / 2], "Capacity class")
	check(kit.recovery_percent() == [30., 26., 20.][model / 2], "Recovery class")
	check(bot.stamina == 100. and bot.kit.battery_capacity() == pack, "Wrong pack")
	for side in ["R", "L", "R"]:
		var before := bot.stamina
		bot.begin_attack(false, false, side)
		check(bot.attacking, "Punch unavailable")
		check(is_equal_approx(before - bot.stamina, kit.strike_cost(int(side == "R"))), "Garage mismatch")
		for tick in 200:
			await physics_frame
			if not bot.attacking:
				break
		check(not bot.attacking, "Stuck arm")
	var left := bot.stamina
	var expected: float = [64., 64., 32.8, 32.8, 22.94, 20.78][model]
	check(absf(left - expected) < .01, "Unexpected charge after three punches")
	check(absf((100. - left) * pack / 100. - 3. * kit.strike_energy(0)) < .01, "Series energy")
	print(kit.label(Kit.HEAD), " pack ", pack, " after three %.2f%%" % left)
	bot.regen_delay = 0.
	for tick in 60:
		await physics_frame
	check(absf(bot.stamina - left - kit.recovery_percent() * .5) < .02, "Recovery rate")
	bot.stamina = 99.99
	await physics_frame
	check(bot.stamina == 100., "Overcharge")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://battery_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for model in 6:
		await trial(model)
	for core in 6:
		var kit := Kit.new()
		kit.models.fill(core)
		var pack := kit.battery_capacity()
		kit.models[Kit.ARM_L] = 0
		kit.models[Kit.FIST_L] = 0
		var left := kit.strike_cost(0)
		for arm in 6:
			for fist in 6:
				kit.models[Kit.ARM_R] = arm
				kit.models[Kit.FIST_R] = fist
				check(kit.battery_capacity() == pack and kit.strike_cost(0) == left, "Cross-talk")
				check(kit.strike_cost(1) > 0. and kit.strike_cost(1) < Rig.B.RESUME_STAMINA, "Unusable arm")
		check(kit.strike_cost(1) > left, "Load ignored")
	quit(int(failed))
