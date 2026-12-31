extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
var stage
var failed := false
var living := false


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
	for tick in 72:
		await physics_frame
	var label := "%d shock=%s" % [profile, shock]
	if shock:
		bot.head_impact()
	else:
		bot.knock_down()
	check(bot.head_shock == shock, label + " classification")
	check(bot.motors[0].get_flag(HingeJoint3D.FLAG_ENABLE_MOTOR) != shock, label + " drive")
	bot.torso.apply_central_impulse(Vector3(1., 0., .32) * bot.total_mass * 1.65)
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
			if living and shock:
				check(bot.recovery_time >= 2., label + " restarted before two seconds")
			if not shock and contact >= 0:
				check(tick - contact <= 1, label + " waited after landing")
		if bot.upright():
			break
	check(down == shock and rising, label + " wrong recovery path")
	check(bot.upright() and bot.planted() and not bot.head_shock, label + " failed to stand")
	print(label, " recovery %.2f s" % bot.recovery_time)


func run() -> void:
	living = OS.get_cmdline_user_args().has("--height")
	stage = load("res://scenes/HeightStand.tscn" if living else "res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://recovery_%d.json" % OS.get_process_id()
	root.add_child(stage)
	for profile in 6:
		await exercise(profile, false)
		await exercise(profile, true)
	quit(1 if failed else 0)
