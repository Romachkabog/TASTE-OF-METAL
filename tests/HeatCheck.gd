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


func trial(pattern: String, heavy: bool, refill := true) -> Vector3:
	var kit := Kit.new()
	kit.models.fill(0)
	if heavy:
		kit.models[Kit.ARM_R] = 4
		kit.models[Kit.FIST_R] = 4
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	bot.position.x = -1.
	stage.rival.position.x = 1.
	for tick in 65:
		await physics_frame
	bot.live = true
	bot.wear_rng.seed = 33
	var glove: Node3D = bot.get_node("ForeR/Glove")
	var first := Vector3.ZERO
	var last := Vector3.ZERO
	for side in pattern:
		# Isolate local heating from shared supply sag.
		if refill:
			bot.stamina = 100.
		else:
			for tick in 360:
				if bot.stamina >= bot.attack_cost(side):
					break
				await physics_frame
			check(bot.stamina >= bot.attack_cost(side), "No recovery")
		var before := bot.stamina
		var previous := glove.global_position
		var speed := 0.
		var ticks := 0
		bot.begin_attack(false, false, side)
		while bot.attacking and ticks < 350:
			await physics_frame
			ticks += 1
			if bot.release_time < 0.:
				speed = maxf(speed, previous.distance_to(glove.global_position) * 120.)
			previous = glove.global_position
		var heat := bot.thermal.heat
		check(ticks > 0 and not bot.attacking and bot.upright(), "Incomplete stroke")
		check(before - bot.stamina <= bot.attack_cost(side) + .001, "Exceeded price")
		if side == "R":
			last = Vector3(ticks, speed, before - bot.stamina)
			if first == Vector3.ZERO:
				first = last
			print("Right %d ticks %.2f m/s cost %.2f shoulder %.2f elbow %.2f" % [
				ticks, speed, last.z, heat.ArmR, heat.ForeR
			])
		for tick in 30:
			await physics_frame
	var peak := bot.thermal.hottest()
	var level: float = bot.thermal.heat[peak]
	if heavy and refill and pattern == "RRRR":
		check(last.x > first.x and last.y < first.y and last.z > first.z, "No thermal tradeoff")
		check(bot.motor_rate(&"ArmL") == 1. and bot.motor_rate(&"ArmR") < 1., "Cross-talk")
		check(bot.shoulders.R.get("angular_drive_x/torque_limit") < kit.shoulder_torque(), "Torque")
		check(bot.cpu_heat == 0. and bot.faults.is_empty(), "Thermal load changed CPU or faults")
	if not heavy:
		check(level < 40., "Stock arm too hot")
	elif not refill:
		check(level > 65., "Mixed load did not heat up in live sequence")
	for tick in 480:
		await physics_frame
	check(bot.thermal.heat[peak] < level, "No cooling")
	if refill:
		check(bot.motor_rate(&"ArmR") == 1. and bot.motor_rate(&"ForeR") == 1., "No recovery")
		check(bot.shoulders.R.get("angular_drive_x/torque_limit") == kit.shoulder_torque(), "Torque reset")
	print("After rest %s %.2f" % [peak, bot.thermal.heat[peak]])
	return last


func check_legs() -> void:
	var kit := Kit.new()
	kit.models.fill(4)
	kit.models[Kit.LEG_L] = 0
	var thermal := Rig.JointHeat.new(kit)
	for tick in 240:
		thermal.cool(1. / 120., true)
		thermal.sample(&"ThighL", 7.)
		thermal.sample(&"ThighR", 7.)
	check(thermal.heat.ThighL > thermal.heat.ThighR, "Overloaded hip did not warm faster")
	check(thermal.rate(&"ThighL") < thermal.rate(&"ThighR"), "No local hip limit")
	check(thermal.heat.ShinL == 0., "Heat leaked to knee")
	for tick in 1200:
		thermal.cool(1. / 120., false)
	check(thermal.rate(&"ThighL") == 1., "Hip stayed limited")


func run() -> void:
	check_legs()
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://heat_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	await trial("RRRR", false)
	var repeated := await trial("RRRR", true)
	var alternate := await trial("RLRLRLR", true)
	check(alternate.x < repeated.x and alternate.y > repeated.y, "Alternating hands ineffective")
	await trial("RRRR", true, false)
	quit(int(failed))
