extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Kit = Rig.Kit
const Forecast = preload("res://scripts/SeriesForecast.gd")
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func trial(core: int, left: int, right: int, cable := false, fists_only := false) -> void:
	var kit := Kit.new()
	kit.models.fill(core)
	for slot in [Kit.ARM_L, Kit.FIST_L]:
		kit.models[slot] = left
		kit.models[slot + 1] = right
	if fists_only:
		kit.models[Kit.ARM_L] = core
		kit.models[Kit.ARM_R] = core
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	for tick in 60:
		await physics_frame
	if cable:
		check(bot.modules.put(3, Rig.Rack.CABLE), "Cable")
	var estimate := Forecast.new(kit, bot.modules)
	bot.live = true
	bot.wear_rng.seed = 33
	var total := 0
	var peak := 0.
	var count := 0
	for side in ["R", "L", "R"]:
		if bot.stamina < bot.attack_cost(side):
			break
		bot.begin_attack(false, false, side)
		check(bot.attacking, "Punch unavailable")
		for tick in 360:
			await physics_frame
			total += 1
			peak = maxf(peak, bot.thermal.heat[bot.thermal.hottest()])
			if not bot.attacking:
				break
		check(not bot.attacking and bot.upright(), "Incomplete stroke")
		count += 1
	print("%d%d%d %d/%d charge %.2f/%.2f seconds %.2f/%.2f heat %.1f/%.1f" % [
		core, left, right, estimate.count, count, estimate.charge, bot.stamina,
		estimate.seconds, total / 120., estimate.heat, peak])
	check(estimate.count == count, "Wrong series length")
	check(absf(estimate.charge - bot.stamina) < 4., "Charge error")
	check(absf(estimate.seconds - total / 120.) < .25, "Time error")
	check(absf(estimate.heat - peak) < 10., "Heat error")


func check_support() -> void:
	var kit := Kit.new()
	kit.models.fill(4)
	var rack := Rig.Rack.new(kit)
	var original := Forecast.new(kit, rack)
	kit.models[Kit.LEG_L] = 0
	var mixed := Forecast.new(kit, rack)
	check(original.support == 1. and mixed.support < 1., "Leg overload ignored")
	check(mixed.limiting == Kit.LABELS[Kit.LEG_L], "Wrong leg")
	check(rack.parts.models[Kit.LEG_L] == 4, "Forecast modified original")


func run() -> void:
	check_support()
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://forecast_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for model in 6:
		await trial(model, model, model)
	for core in [0, 2, 4]:
		for arm in [0, 2, 4]:
			if arm != core:
				await trial(core, core, arm)
				await trial(core, arm, arm)
	await trial(0, 0, 0, true)
	for core in [1, 3, 5]:
		await trial(core, 5, 1, false, true)
		await trial(core, 1, 5, false, true)
		await trial(core, 5, 1)
	quit(int(failed))
