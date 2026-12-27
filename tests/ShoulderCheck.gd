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


func trial(core: int, arm: int) -> Vector3:
	var kit := Kit.new()
	kit.models.fill(core)
	kit.models[Kit.ARM_R] = arm
	kit.models[Kit.FIST_R] = arm
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	bot.position.x = -1.
	stage.rival.position.x = 1.
	for tick in 65:
		await physics_frame
	bot.yield_arms(true)
	bot.yield_arms(false)
	for joint in bot.shoulders.values():
		for axis in ["x", "y", "z"]:
			check(joint.get("angular_drive_%s/torque_limit" % axis) == kit.shoulder_torque(), "Torque reset")
	check(bot.shoulder_rates.L == 1., "Other shoulder slowed")
	bot.live = true
	bot.wear_rng.seed = 33
	var glove: Node3D = bot.get_node("ForeR/Glove")
	var previous := glove.global_position
	var speed := 0.
	var release := 0
	var ticks := 0
	bot.begin_attack(false, false, "R")
	while bot.attacking and ticks < 300:
		await physics_frame
		ticks += 1
		if release == 0:
			speed = maxf(speed, previous.distance_to(glove.global_position) * 120.)
			if bot.release_time >= 0.:
				release = ticks
		previous = glove.global_position
	check(release > 0 and not bot.attacking and bot.upright(), "Incomplete stroke")
	print("Core %d arm %d load %.2f speed %.2f m/s draw %d recovery %d" % [core, arm, kit.shoulder_load(1), speed, release, ticks - release])
	return Vector3(speed, release, ticks - release)


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://shoulder_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for arm in [0, 4]:
		var light := await trial(0, arm)
		var medium := await trial(2, arm)
		var heavy := await trial(4, arm)
		if arm == 4:
			check(light.x < medium.x and medium.x < heavy.x, "Heavy glove speed ignored load")
		check(light.y > heavy.y and light.z > heavy.z, "Core ignored")
		check(medium.y <= light.y and medium.y >= heavy.y, "Medium timing")
	quit(int(failed))
