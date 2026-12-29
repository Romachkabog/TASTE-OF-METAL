extends "res://tests/CrossCheck.gd"


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://cross-mixed-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for side in ["L", "R"]:
		for model in [0, 5]:
			await mixed(side, model)
	ring.free()
	quit(int(failed))


func mixed(side: String, model: int) -> void:
	ring.judge.phase = ring.Phase.READY
	for profile in ring.loadouts:
		profile.kit = Roster.preset(2).kit
	var profile = ring.loadouts[0]
	profile.preset_stances[profile.choice].left = side == "R"
	profile.kit.models[Rig.Kit.FIST_R if side == "R" else Rig.Kit.FIST_L] = model
	ring.prepare()
	var a = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.53
	b.position.x = .53
	for t in 80:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var ai := AI.new(22)
	ai.program.stance.hands[str(Action.BODY)] = 2
	ai.strike(a, b, Action.BODY)
	check(a.hand == side and a.rear_cross() and not a.high_target, "AI ignored rear hand order")
	var hit := Hit.new()
	for i in 150:
		await physics_frame
		if hit.sample(a, b):
			check(hit.receiver == b.torso, "Missed body")
			check(is_equal_approx(a.cross_mass, 1. if model == 5 else 0.), "Wrong glove mass")
			print("Rear ", side, " glove ", model, " load ", a.cross_mass, " zone ", hit.zone)
			hit.resolve(a, b)
			return
	check(false, "No cross contact")
