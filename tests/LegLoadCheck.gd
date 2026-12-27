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


func trial(legs: int) -> Vector3:
	var kit := Kit.new()
	kit.models.fill(4)
	for slot in [Kit.LEG_L, Kit.LEG_R, Kit.FOOT_L, Kit.FOOT_R]:
		kit.models[slot] = legs
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	bot.position.x = -1.45
	stage.rival.position.x = 3.
	for tick in 65:
		await physics_frame
	var start := bot.pelvis.global_position.x
	bot.live = true
	bot.wear_rng.seed = 33
	bot.stride = 1.
	var launch := 0
	for tick in 144:
		await physics_frame
		if not launch and bot.feet.swing != 0:
			launch = tick + 1
	var stop := bot.pelvis.global_position.x
	bot.stride = 0.
	var brake := 0
	var coast := 0.
	for tick in 180:
		await physics_frame
		coast = maxf(coast, bot.pelvis.global_position.x - stop)
		if not brake and bot.feet.intent.is_zero_approx():
			brake = tick + 1
	print("Leg %d mass %.0f pace %.3f launch %d brake %d travel %.3f coast %.3f" % [legs, kit.total(), bot.step_rate, launch, brake, stop - start, coast])
	check(launch > 0 and brake > 0 and stop - start > .25, "No stride")
	check(bot.upright() and bot.planted() and bot.feet.swing == 0, "Failed stop")
	bot.knock_down()
	bot.torso.apply_central_impulse(Vector3.RIGHT * bot.total_mass * 1.6)
	for tick in 1200:
		await physics_frame
		if bot.upright():
			print("Recovered at %.2f s" % ((tick + 1) / 120.))
			break
	check(bot.upright() and bot.planted(), "Failed recovery")
	return Vector3(launch, brake, coast)


func asymmetric() -> void:
	var kit := Kit.new()
	for profile in 6:
		kit.models.fill(profile)
		check(kit.leg_load(0) == 1. and kit.leg_load(1) == 1., "Stock rating")
	kit.models.fill(4)
	kit.models[Kit.LEG_L] = 0
	stage.loadouts[0].kit = kit
	stage.prepare()
	var bot: Rig = stage.rig
	check(kit.leg_load(0) > 1.8 and kit.leg_load(1) < 1., "Wrong leg rating")
	bot.feet.swing = 1
	var left := bot.support_reserve()
	bot.feet.swing = -1
	var right := bot.support_reserve()
	bot.feet.swing = 0
	check(left < bot.support_reserve() and bot.support_reserve() < right, "Wrong stance leg")
	bot.relaxed = 1.
	check(bot.support_reserve() == 1., "Return to corner penalized")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://legload_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	var light := await trial(0)
	var medium := await trial(2)
	var heavy := await trial(4)
	check(light.x > medium.x and medium.x > heavy.x, "Missing launch delay")
	check(light.y > medium.y and medium.y > heavy.y, "Missing braking delay")
	check(light.z > heavy.z, "No extra stopping distance")
	asymmetric()
	quit(int(failed))
