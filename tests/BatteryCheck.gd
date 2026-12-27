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
		check(is_equal_approx(before - bot.stamina, kit.strike_cost(int(side == "R")) * Rig.DriveEnergy.START), "Wrong launch debit")
		for tick in 200:
			await physics_frame
			if not bot.attacking:
				break
		check(not bot.attacking, "Stuck arm")
	var left := bot.stamina
	var limit := 3. * kit.strike_cost(0)
	check(100. - left <= limit + .01, "Unexpected charge after three punches")
	check(100. - left > limit * .70, "Series energy")
	print(kit.label(Kit.HEAD), " pack ", pack, " after three %.2f%%" % left)
	bot.regen_delay = 0.
	for tick in 60:
		await physics_frame
	check(absf(bot.stamina - left - kit.recovery_percent() * .5) < .02, "Recovery rate")
	bot.stamina = 99.99
	await physics_frame
	check(bot.stamina == 100., "Overcharge")


func measure(action: String, heavy_arm := false, cable := false) -> float:
	var kit := Kit.new()
	kit.models.fill(0)
	if heavy_arm:
		kit.models[Kit.ARM_R] = 4
		kit.models[Kit.FIST_R] = 4
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	for tick in 65:
		await physics_frame
	bot.live = action != "bell"
	bot.wear_rng.seed = 33
	bot.regen_delay = 4.
	if cable:
		check(bot.modules.put(3, Rig.Rack.CABLE), "Cable installation")
	match action:
		"walk", "bell":
			bot.stride = 1.
		"guard":
			bot.guarding = true
		"strike", "interrupt":
			bot.begin_attack(false, false, "R")
			if action == "interrupt":
				bot.failure_time = .055
	for tick in 144:
		await physics_frame
		if action in ["strike", "interrupt"] and not bot.attacking:
			break
	var cost := 100. - bot.stamina
	print(action, " heavy ", heavy_arm, " cable ", cable, " cost %.3f" % cost)
	if action == "strike":
		check(cost <= bot.attack_cost("R") + .001, "Double charge")
	return cost


func check_work() -> void:
	var normal := await measure("strike")
	var partial := await measure("interrupt")
	var wired := await measure("strike", false, true)
	var heavy := await measure("strike", true)
	check(partial < normal and partial > 0., "Interrupted stroke")
	check(absf(wired / normal - .82) < .002, "Cable applied twice or ignored")
	check(heavy > normal * 2., "Heavy arm too cheap")
	var idle := await measure("idle")
	var guard := await measure("guard")
	var walk := await measure("walk")
	var bell := await measure("bell")
	check(is_zero_approx(idle) and is_zero_approx(bell), "Idle or post-bell drain")
	check(guard > .5 and walk > .5, "Missing continuous drain")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://battery_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for model in 6:
		await trial(model)
	await check_work()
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
