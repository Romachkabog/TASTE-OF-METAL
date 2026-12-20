extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Moves = preload("res://scripts/ShowMove.gd")
const Kit = preload("res://scripts/RobotKit.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	root.push_input(ev, true)


func garage() -> void:
	var raw := Kit.new().data()
	raw.erase("greeting")
	raw.erase("celebration")
	check(Kit.decode(raw).greeting == 0, "Legacy kit")
	raw.greeting = 9
	raw.celebration = -1
	check(Kit.decode(raw).celebration == 0 and Kit.decode(raw).greeting == 0, "Invalid move")
	stage.menu.open_setup(false)
	stage.open_garage()
	var g = stage.garage
	var p = g.presentation
	g.open_presentation()
	p.choose(Moves.BOW)
	press(KEY_ESCAPE)
	check(paused and g.visible and p.sim == null and g.kit.greeting == 0, "Cancel preview")
	for side in 2:
		g.show_profile(side)
		g.open_presentation()
		p.choose(Moves.THREAT + side)
		p.choose(Moves.CHAMPION + side)
		for i in 135:
			await physics_frame
		check(p.sim.boxer.gesture.weight > .5, "Preview did not animate")
		p.accept()
		check(paused and p.sim == null, "Preview left space active")
	g.show_profile(0)
	g.store_record()
	g.accept_build(false)
	var saved = stage.Loadout.load_pair(stage.save_path)
	check(saved[0].kit.greeting == 1 and saved[1].kit.celebration == 2, "Independent persistence")
	var archived = stage.Garage.read_archive(stage.save_path)
	check(archived[0].kit.celebration == 1, "Archive lost selection")


func match_flow() -> void:
	stage.start_bout(100)
	var j = stage.judge
	var clock: float = j.remaining
	check(stage.subject == 0 and stage.rig.kit.greeting == Moves.THREAT, "Opening shot")
	for i in 150:
		await physics_frame
	check(stage.rig.gesture.weight > .9 and stage.rival.gesture.weight == 0., "First entrance")
	press(KEY_P)
	var frozen: float = j.intro
	for i in 10:
		await physics_frame
	check(j.intro == frozen and stage.match_paused, "Paused show moved")
	press(KEY_P)
	for i in 310:
		await physics_frame
	check(stage.subject == 1 and stage.rival.gesture.weight > .9, "Second entrance")
	check(
		j.remaining == clock and j.score == [0, 0] and stage.brains[0].strikes == 0,
		"Show affected bout"
	)
	press(KEY_ENTER)
	check(j.intro == 2. and stage.subject == -1 and stage.rival.gesture.weight == 0., "Skip")
	for i in 250:
		await physics_frame
	check(j.phase == stage.Phase.FIGHT and stage.rig.live, "Gong")
	stage.rig.apply_damage(&"ArmR", 10000)
	stage.rival.apply_damage(&"Head", 10000)
	for i in 250:
		await physics_frame
	check(stage.celebration and j.winner == 0 and not stage.scorecard.visible, "KO victory")
	check(
		(
			stage.rig.gesture.primary == "L"
			and not stage.rig.shoulders.has("R")
			and stage.rig.get_node("ArmR").collision_layer == Rig.DEBRIS_LAYER
		),
		"Missing hand"
	)
	var points = j.score.duplicate()
	press(KEY_ENTER)
	check(
		stage.scorecard.visible and stage.replay.tape != null and not stage.tape.recording, "Reveal"
	)
	check(
		stage.tape.counts.has(Tape.ENTRY_STATUS) and stage.tape.counts.has(Tape.VICTORY_STATUS),
		"Missing tape"
	)
	check(j.score == points and stage.rig.gesture.weight == 0., "Victory changed verdict")
	stage.rounds = 1
	stage.start_bout(12)
	stage.skip_show()
	j = stage.judge
	j.phase = stage.Phase.FIGHT
	j.record_hit(1, 7)
	j.remaining = .01
	var played := false
	for i in 2000:
		await physics_frame
		played = played or (stage.celebration and stage.rival.gesture.weight > .9)
		if stage.scorecard.visible:
			break
	check(
		played and stage.scorecard.visible and j.winner == 1 and j.score == [0, 7],
		"Points celebration"
	)
	stage.start_bout(13)
	stage.judge.finish(-1, "Ничья")
	stage.show_decision()
	check(not stage.celebration and stage.scorecard.visible, "Draw celebrated")


func moves() -> void:
	stage.prepare()
	stage.set_process(false)
	var bot: Rig = stage.rig
	for profile in [0, 4, 6]:
		var kit := Kit.new()
		if profile == 6:
			kit.models = [1, 1, 5, 0, 5, 0, 0, 4, 0, 4]
		else:
			kit.models.fill(profile)
		for id in Moves.NAMES.size():
			var plan := Rig.Stance.new()
			plan.left = profile == 6
			plan.kind = profile % 4
			bot.reset(false, {}, kit, plan)
			for i in 60:
				await physics_frame
			var a: Node3D = bot.get_node("Fore" + bot.lead_hand + "/Glove")
			var b: Node3D = bot.get_node("Fore" + Rig.Stance.other(bot.lead_hand) + "/Glove")
			var start := a.global_position
			var travel := 0.
			var closest := INF
			var high := 0.
			var wide := 0.
			var frames := roundi(120. * (Moves.INTRO if id < Moves.COUNT else Moves.WIN))
			for i in frames:
				bot.gesture.sample(bot, id, float(i) / frames)
				await physics_frame
				travel = maxf(travel, start.distance_to(a.global_position))
				closest = minf(closest, a.global_position.distance_to(b.global_position))
				wide = maxf(wide, a.global_position.distance_to(b.global_position))
				if (
					i > frames * .6
					and i < frames * .74
					and (
						minf(a.global_position.y, b.global_position.y)
						> bot.get_node("Head").global_position.y + .12
					)
				):
					high += 1.
			var context := "%d / %s" % [profile, Moves.NAMES[id]]
			check(
				travel > .14 and bot.upright() and not bot.can_hit() and bot.gesture.weight == 0.,
				context
			)
			if id == Moves.RESPECT:
				check(closest < .34, context + " fists too far apart")
			if id == Moves.TRIUMPH:
				check(high > frames * .10, context + " unstable overhead hold")
			if id == Moves.CROWD:
				check(wide > 1.60, context + " short reach")
	bot.reset(false)
	bot.faults = {&"ArmR": true, &"LegL": true}
	bot.gesture.sample(bot, Moves.CHAMPION, .65)
	check(
		bot.gesture.primary == "L" and bot.gesture.sink == 0. and bot.gesture.shift == 0.,
		"Fault fallback"
	)
	bot.knock_down()
	bot.gesture.sample(bot, Moves.CHAMPION, .65)
	check(bot.gesture.weight == 0., "Celebrating while down")


func run() -> void:
	stage = load("res://scenes/Main.tscn").instantiate()
	stage.save_path = "user://show_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await garage()
	await match_flow()
	await moves()
	for suffix in ["", ".match", ".garage"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.save_path + suffix))
	print(
		"Show panel, save, skip, pause, KO, points, draw, replay, 30 full clips and faults checked"
	)
	quit(int(failed))
