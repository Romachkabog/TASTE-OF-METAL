# godot --headless --fixed-fps 120 --script tests/WearCheck.gd
extends SceneTree

const Tape = preload("res://scripts/MatchTape.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Kit = preload("res://scripts/RobotKit.gd")
const Rack = preload("res://scripts/ModuleRack.gd")
var failed := false
var stage


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func sample(frames := 1) -> int:
	for tick in frames * 2:
		stage.tape.capture(stage.judge)
	var frame: int = stage.tape.board.size() - 1
	stage.wear_view.display(frame)
	return frame


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://wear%d.json" % Time.get_ticks_usec()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	stage.rounds = 2
	stage.start_bout(44)
	for tick in 12:
		await physics_frame
	var bot = stage.rig
	var live = stage.wear_view
	var tape: Tape = stage.tape
	var clean := sample()
	check(live.used_puffs == 0 and live.used_streaks == 0, "Pristine robot emits particles")
	var hit := Hit.new()
	hit.receiver = bot.get_node("ArmR")
	var local := Vector3(.04, .147, .093)
	hit.impact = hit.receiver.to_global(local)
	hit.damage = bot.apply_damage(&"ArmR", bot.capacity.ArmR * .72)
	tape.impact(hit, "Hit", false)
	var peak := roundi(bot.wear(&"ArmR") * 255.)
	bot.cpu_heat = 79.
	bot.faults[&"ArmR"] = true
	var damaged := sample(51)
	check(tape.dents[5].local.is_equal_approx(local), "Contact origin")
	check(live.peaks[5] == peak + 256 and live.peaks[6] == peak, "Arm and fist wear")
	check(live.peaks[3] == 0 and live.peaks[18] == 0, "Wear leaked to another limb or fighter")
	check(live.used_puffs == 12 and live.used_streaks > 0, "Steam, smoke and drive failure")
	var spark: Transform3D = live.streaks[0].transform
	check(live.lamps[2][0].lamp.albedo_color.r > .9, "Cold visor on hot CPU")
	stage.judge.phase = stage.Phase.FIGHT
	stage.judge.bell()
	stage.start_walk()
	stage.finish_walk()
	var plan = stage.corner.plans[0]
	plan.toggle_restart(&"ArmR")
	plan.cool(2)
	plan.repair(&"ArmR", 10)
	stage.advance_round()
	var repaired := sample(55)
	check(bot.faults.is_empty() and live.used_puffs == 0, "Still smoking after repair")
	check(live.peaks[5] == peak + 256, "Corner erased impact")
	bot.modules.put(3, Rack.PATCH)
	var hp: int = bot.hp.ArmR
	bot.passive_tick(Rack.REPAIR_SECONDS)
	sample()
	check(bot.hp.ArmR > hp and live.peaks[6] == peak, "Passive repair repainted the fist")
	bot.stamina = 0.
	sample(25)
	check(live.used_puffs == 6, "Missing thermal cutout")
	bot.stamina = 100.
	bot.apply_damage(&"ArmR", 2000)
	sample()
	check(live.peaks[5] == 511 and is_instance_valid(live.panels[5][0].mesh), "Loose armour lost")
	stage.judge.finish(0, "Test")
	stage.show_decision()
	stage.replay.play(false)
	var replay = stage.replay.view.wear_view
	stage.replay.seek(repaired)
	check(replay.peaks[5] == peak + 256 and replay.used_puffs == 0, "Replay repair")
	stage.replay.seek(clean)
	check(
		(
			replay.panels[5][0].mesh.material_override == replay.panels[5][0].clean
			and replay.used_streaks == 0
		),
		"Future damage before contact"
	)
	stage.replay.seek(damaged)
	check(
		replay.used_streaks > 0 and replay.streaks[0].transform.is_equal_approx(spark),
		"Particle drift on seek"
	)
	check(replay.panels[5][0].mesh.material_override is ShaderMaterial, "Missing replay paint")
	stage.replay.close()
	for model in 6:
		var kit := Kit.new()
		kit.models.fill(model)
		stage.profiles[0].kit = kit
		stage.start_bout(18)
		sample()
		check(
			live.peaks[5] == 0 and stage.tape.dents.is_empty() and not live.puffs[0].visible,
			"Rematch retained damage"
		)
		check(not live.lamps[2].is_empty(), "Missing visor on model %s" % model)
		for zone in Tape.ZONES:
			bot.apply_damage(zone, bot.capacity[zone] * .7)
		sample()
		for link in Tape.PARTS.size():
			check(
				not live.panels[link].is_empty() and live.peaks[link] > 0,
				"No wear on %s/%s" % [model, Tape.PARTS[link]]
			)
		stage.judge.finish(0, "Test")
		stage.show_decision()
	print("Wear, sparks, heat, repair, detachment, rewind and six model sets checked")
	quit(1 if failed else 0)
