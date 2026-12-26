extends SceneTree

const Practice = preload("res://scripts/Practice.gd")
const AI = preload("res://scripts/BoxerAI.gd")
const P = Practice.P
const A = P.Action
var failed := false
var stage
var menu


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev, true)


func click(item: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = item.get_global_rect().get_center()
	ev.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev, true)


func scoring() -> void:
	var d := Practice.new()
	var hit := {"blocked": true, "damage": 15, "zone": &"Torso"}
	var ai := AI.new(1)
	d.lesson = Practice.BODY
	d.impact(hit, ai)
	hit.blocked = false
	hit.damage = 0
	d.impact(hit, ai)
	hit.damage = 5
	d.impact(hit, ai)
	check(d.count == 1 and not d.achieved(), "Blocked or no-damage tap counted")
	d.impact(hit, ai)
	check(d.achieved(), "Body goal unreachable")
	d.lesson = Practice.COUNTER
	d.reset()
	ai.active_action = A.JAB
	d.impact(hit, ai)
	ai.active_action = A.COUNTER
	d.impact(hit, ai)
	check(d.count == 1, "Wrong counter credit")
	d.lesson = Practice.ESCAPE
	d.reset()
	var motion := Practice.Motion.new()
	var robot := {"motion": motion}
	motion.kind = Practice.Motion.CUT
	d.observe(robot, .01)
	d.impact(hit, ai)
	motion.released = true
	d.observe(robot, .01)
	motion.kind = Practice.Motion.NONE
	d.observe(robot, Practice.WINDOW + .01)
	d.impact(hit, ai)
	motion.kind = Practice.Motion.BACK
	d.observe(robot, .01)
	d.impact(hit, ai)
	d.observe(robot, .01)
	d.impact(hit, ai)
	check(d.count == 1 and d.escapes == 2, "Unlaunched, expired or reused evasion")
	d.lesson = Practice.CHAIN
	d.reset()
	ai.combo.plan = P.sequence("Series", [A.DASH, A.JAB, A.BODY])
	ai.combo.source = 4
	for i in 3:
		ai.combo.step = i
		d.impact(hit, ai)
	ai.combo.stop("Test")
	d.impact(hit, ai)
	check(d.count == 1, "Movement or stale series counted as a punch")


func interruption() -> void:
	var d := Practice.new()
	var ai := AI.new(33)
	d.lesson = Practice.CHAIN
	ai.combo.start(4, P.sequence("Double", [A.JAB, A.CROSS]), stage.rig)
	d.interrupted(stage.rig, ai)
	check(d.falls_in_combo == 0, "Opponent fall credited to trainee")
	stage.rig.knock_down()
	d.interrupted(stage.rig, ai)
	check(d.falls_in_combo == 1 and d.advice(ai).contains("Падений"), "Missing interruption advice")
	d.reset()
	check(d.falls_in_combo == 0, "Stale fall")
	stage.prepare()


func counter_technique() -> void:
	var bot = stage.rig
	var foe = stage.rival
	for manual in [false, true]:
		stage.prepare()
		bot.position.x = -.535
		foe.position.x = .535
		var program := P.new(2)
		if manual:
			program.stance.hands[str(A.COUNTER)] = 2
		var ai := AI.new(72, program)
		ai.next_hand = P.Stance.other(bot.lead_hand)
		ai.program.readout.observe(bot, foe, 1.07, 0.)
		foe.guarding = true
		foe.high_guard = not manual
		ai.launch(bot, foe, A.COUNTER)
		check(bot.high_target == manual, "Counter ignored visible cover")
		if manual:
			check(bot.hand != bot.lead_hand, "Counter overwrote assigned hand")
		else:
			check(
				bot.hand == bot.lead_hand and bot.technique == AI.Punch.STEP_JAB,
				"No lead step at range"
			)
	stage.prepare()


func selection() -> void:
	var saved = stage.loadouts[0].data().duplicate(true)
	press(KEY_T)
	await process_frame
	click(menu.practice_action)
	check(menu.exercises.visible, "Cannot open exercises with mouse")
	press(KEY_C)
	check(not stage.editor.visible, "Modal leaked input")
	for i in 4:
		click(menu.exercises.picks[i])
		check(menu.exercises.pick == i, "Cannot select exercise")
		var chip := Practice.example(i)
		var loaded := P.from_data(JSON.parse_string(JSON.stringify(chip.data())))
		check(loaded != null and loaded.data() == chip.data(), "Invalid example %d" % i)
		var enemy := Practice.opponent(i)
		if i == Practice.BODY:
			check(enemy.kit.title == "Клепальщик", "Wrong first rival")
			check(menu.exercises.rival.model.has_node("Torso/Torso_Patch"), "Missing 001 in practice")
		check(
			Practice.Loadout.decode(JSON.parse_string(JSON.stringify(enemy.data()))) != null,
			"Invalid opponent"
		)
	press(KEY_ESCAPE)
	check(menu.setup.visible and not menu.exercises.visible, "Modal cancel")
	menu.cycle(0, 1)
	var before = menu.fighters()[0].data().duplicate(true)
	press(KEY_U)
	press(KEY_1)
	press(KEY_A)
	check(stage.drill.lesson == 0 and menu.fighters()[0].data() == before, "Own program changed")
	press(KEY_G)
	stage.garage.kit.title = "Trial"
	stage.garage.accept_build(false)
	check(menu.fighters()[0].kit.title == "Trial", "Lost temporary edits")
	press(KEY_ESCAPE)
	check(menu.fighters()[0].data() == before and not stage.drill.active, "Trial leaked into guest")
	menu.cycle(0, -1)
	press(KEY_U)
	press(KEY_3)
	press(KEY_ENTER)
	check(menu.fighters()[0].custom.data() == Practice.example(2).data(), "Wrong example")
	press(KEY_C)
	check(stage.editor.visible and stage.editor.drafts[0].choice == 6, "Cannot edit example")
	press(KEY_ESCAPE)
	check(
		not FileAccess.file_exists(stage.save_path) and stage.loadouts[0].data() == saved,
		"Trial touched garage"
	)


func bout() -> void:
	var format := [stage.rounds, stage.length_index]
	press(KEY_N)
	press(KEY_T)
	press(KEY_SPACE)
	var seed_used: int = stage.match_seed
	check(
		stage.judge.round_seconds == 15. and stage.judge.round_limit == 1 and stage.subject < 0,
		"Practice format"
	)
	for i in 400:
		await physics_frame
	press(KEY_P)
	var frozen := [stage.judge.remaining, stage.drill.escape_time]
	for i in 16:
		await physics_frame
	check(paused and frozen == [stage.judge.remaining, stage.drill.escape_time], "Pause leak")
	press(KEY_P)
	for i in 3300:
		await physics_frame
		if stage.service.visible:
			stage.resume_service()
		if stage.scorecard.visible:
			break
	check(
		stage.scorecard.practice.is_visible_in_tree() and stage.replay.autoplay < 0.,
		"Missing feedback"
	)
	check(stage.drill.escapes > 0 and stage.drill.count <= stage.landed[0], "Bad live count")
	check(menu.exercises.previous[2] != "", "No comparison")
	var last: String = menu.exercises.previous[2]
	press(KEY_SPACE)
	check(
		stage.match_seed == seed_used and stage.drill.count == 0 and not stage.scorecard.visible,
		"Rematch failed"
	)
	stage.judge.finish(-1, "Draw")
	stage.show_decision()
	check(stage.scorecard.comparison.text == last, "Prior result lost")
	press(KEY_R)
	press(KEY_ESCAPE)
	check(not stage.drill.active and format == [stage.rounds, stage.length_index], "Leaked format")
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	press(KEY_U)
	check(
		not menu.exercises.visible and not menu.practice_action.visible and not stage.training,
		"Free play leak"
	)
	press(KEY_SPACE)
	check(
		stage.subject == 0 and stage.judge.round_limit == stage.rounds, "Missing normal entrances"
	)


func run() -> void:
	scoring()
	stage = load("res://scenes/Main.tscn").instantiate()
	stage.save_path = "user://drill_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	menu = stage.menu
	await process_frame
	counter_technique()
	interruption()
	await selection()
	await bout()
	for ext in ["", ".match", ".garage"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.save_path + ext))
	print(
		"Practice objectives, examples, temporary builds, timing, feedback, retry and free fight checked"
	)
	quit(int(failed))
