extends "res://tests/RunCheck.gd"

const Weighted = preload("res://scripts/MassRig.gd")
const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var tall := args.has("--height")
	args.erase("--height")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/HeightStand.tscn" if tall else "res://scenes/MassStand.tscn").instantiate()
	ring.save_path = "user://mass-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	# Preserve the number of commanded strides. SteadyCheck compares equal time.
	for profile in [2, 0, 4]:
		await run_trial(profile, 0, null, roundi(100. / ring.rig.run_tempo()))
	for i in [3, 4]:
		await run_trial(10 + i, 0, Roster.preset(i).kit, roundi(100. / ring.rig.run_tempo()))
	check_builds(ring.rig)
	quit(int(failed))


func check_builds(bot: Weighted) -> void:
	var limits := [Vector2(220, 280), Vector2(280, 380), Vector2(380, 550)]
	for i in 6:
		var kit := Roster.preset(i).kit
		bot.reset(false, {}, kit)
		var total := 0.
		for slot in kit.models.size():
			total += bot.installed(slot)
		var band: Vector2 = limits[kit.weight_class(kit.CORE)]
		print(kit.title, " ", kit.total(), " -> ", total, " kg")
		check(is_equal_approx(bot.total_mass, total), "Part sum " + kit.title)
		check(total >= band.x and total <= band.y, "Mass band " + kit.title)
	var mixed := Actor.Kit.new()
	mixed.models.fill(2)
	bot.reset(false, {}, mixed)
	var before := bot.total_mass
	var arm: RigidBody3D = bot.get_node("ForeL")
	var inertia := arm.inertia.x
	var fist := bot.installed(mixed.FIST_L)
	mixed.models[mixed.FIST_L] = 4
	bot.reset(false, {}, mixed)
	check(is_equal_approx(bot.total_mass, before - fist + bot.installed(mixed.FIST_L)), "Fist mass")
	check(bot.get_node("ForeL").inertia.x > inertia, "Fist inertia")
	check(is_equal_approx(bot.get_node("ForeR").inertia.x, inertia), "Other arm changed")
