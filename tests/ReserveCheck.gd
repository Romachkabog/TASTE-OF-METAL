extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func exercise(profile: int, shock: bool) -> void:
	var kit := Rig.Kit.new()
	kit.models.fill(profile)
	stage.loadouts[0].kit = kit
	stage.prepare()
	stage.rival.position.x = 2.
	var bot: Rig = stage.rig
	bot.position.x = -1.86
	for tick in 72:
		await physics_frame
	bot.live = not shock
	bot.stamina = 0.
	bot.regen_delay = 15.
	bot.energy.cover(100.)
	var label := "%d shock=%s" % [profile, shock]
	if shock:
		bot.head_impact()
	else:
		bot.knock_down()
	check(bot.head_shock == shock, label + " classification")
	check(bot.motors[0].get_flag(HingeJoint3D.FLAG_ENABLE_MOTOR) != shock, label + " drive")
	bot.torso.apply_central_impulse(Vector3(-1., 0., .18) * bot.total_mass * 1.65)
	var down := false
	var rising := false
	var contact := -1
	for tick in 1200:
		await physics_frame
		if bot.phase == Rig.Phase.FALLING and not shock and tick > 0:
			check(bot.targets.Head < bot.targets.Torso and bot.targets.ForeL > 2., label + " cover")
			if bot.landed_on_mat() and contact < 0:
				contact = tick
		if bot.phase == Rig.Phase.DOWN:
			down = true
		if bot.phase == Rig.Phase.RISING and not rising:
			rising = true
			if not shock and contact >= 0:
				check(tick - contact <= 1, label + " waited after landing")
		if bot.upright():
			break
	check(down == shock and rising, label + " wrong recovery path")
	check(bot.upright() and bot.planted() and not bot.head_shock, label + " failed to stand")
	check(bot.energy.reserve < Rig.DriveEnergy.SAFETY and bot.stamina == 0., label + " safety power")
	print(label, " recovery %.2f s reserve %.2f" % [bot.recovery_time, bot.energy.reserve])


func cover_test() -> void:
	stage.prepare()
	var bot: Rig = stage.rig
	for tick in 72:
		await physics_frame
	bot.live = true
	bot.wear_rng.seed = 33
	bot.regen_delay = 10.
	bot.stride = 1.
	var normal := bot.travel_request()
	bot.stamina = 0.
	check(bot.travel_request().length() < normal.length(), "Long stride on empty battery")
	bot.stride = 0.
	for move in [Rig.Punch.STRAIGHT, Rig.Punch.HEADBUTT, Rig.Punch.KICK]:
		bot.begin_attack(true, false, "R", null, move)
		check(not bot.attacking and bot.energy.reserve == Rig.DriveEnergy.CAPACITY, "Reserve attack")
	check(bot.can_guard(), "No emergency guard")
	bot.guarding = true
	for tick in 300:
		await physics_frame
		if not bot.guarding:
			print("Emergency guard %.2f s" % ((tick + 1) / 120.))
			check(tick > 60, "Premature guard release")
			break
	check(not bot.can_guard() and not bot.guarding, "Endless block")
	check(bot.upright() and bot.energy.reserve == Rig.DriveEnergy.SAFETY, "Lost protected reserve")
	bot.regen_delay = 0.
	for tick in 600:
		await physics_frame
	check(bot.energy.reserve == Rig.DriveEnergy.CAPACITY and bot.can_guard(), "No recharge")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://recovery_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	await cover_test()
	for profile in 6:
		await exercise(profile, false)
		await exercise(profile, true)
	quit(1 if failed else 0)
