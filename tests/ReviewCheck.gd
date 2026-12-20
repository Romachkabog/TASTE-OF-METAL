extends SceneTree

const P = preload("res://scripts/Practice.gd")
var stage
var failed := false


func _initialize():
	call_deferred("run")


func check(ok: bool, reason: String):
	if not ok:
		push_error(reason)
		failed = true


func press(key: Key):
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	root.push_input(ev, true)


func run():
	stage = load("res://scenes/Main.tscn").instantiate()
	stage.save_path = "user://review_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	var panel = stage.review_panel
	press(KEY_T)
	press(KEY_U)
	press(KEY_4)
	press(KEY_ENTER)
	press(KEY_X)
	var trainee = stage.menu.fighters()[0]
	check(
		trainee.choice == 7 and trainee.make_chip().data() == P.reply_series().data(), "Reply chip"
	)
	var copy = P.P.from_data(JSON.parse_string(JSON.stringify(trainee.custom.data())))
	check(copy != null and stage.loadouts[0].choice == 0, "Original mutated")
	press(KEY_X)
	press(KEY_SPACE)
	press(KEY_B)
	check(not panel.visible and stage.brains[0].stats == stage.rig.audit, "Review during fight")
	for i in 3400:
		await physics_frame
		if stage.service.visible:
			stage.resume_service()
		if stage.scorecard.visible:
			break
	for i in 2:
		var ai = stage.brains[i]
		var stats = ai.stats
		var dealt := 0
		for row in stats.damage:
			check(row >= 0 and ai.activations[row] > 0, "Wrong rule")
			dealt += stats.damage[row]
		check(
			dealt == stage.judge.damage[i] and stats.clean == stage.landed[i], "Wrong attribution"
		)
		check(stats.misses + stats.clean + stats.blocked <= ai.strikes, "Double count")
	check(stage.rig.audit == null, "Still tracking")
	press(KEY_B)
	check(panel.visible and not panel.public_only and stage.replay.autoplay < 0, "No review")
	press(KEY_2)
	press(KEY_RIGHT)
	check(panel.index == 0 and panel.side == 1, "Navigation")
	press(KEY_SPACE)
	check(panel.visible and stage.judge.phase == stage.Phase.FINISHED, "Input leakage")
	press(KEY_ESCAPE)
	check(not panel.visible and panel.rounds.is_empty(), "Cannot close")
	var history = [stage.brains, stage.brains]
	panel.open(history, stage.names, false)
	check(
		(
			panel.values[0][0].text
			== "Чисто  %d из %d" % [2 * stage.landed[0], 2 * stage.brains[0].strikes]
		),
		"Total"
	)
	press(KEY_LEFT)
	check(
		(
			panel.index == 1
			and (
				panel.values[0][0].text
				== "Чисто  %d из %d" % [stage.landed[0], stage.brains[0].strikes]
			)
		),
		"Round"
	)
	panel.hide()
	panel.open(history, stage.names, true)
	check(
		panel.grid[0][0].text == "БОЕЦ" and not panel.values[0][3].text.contains("ЦПУ"),
		"Shared stats"
	)
	for line in panel.grid:
		for item in line:
			check(
				item.tooltip_text.is_empty() and not item.text.contains("Смена уровня"),
				"Private rule"
			)
	press(KEY_B)
	press(KEY_SPACE)
	check(
		not panel.visible and stage.brains[0].stats.clean == 0 and stage.history.size() == 1,
		"Reset"
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.save_path + ".match"))
	print("Practice, live attribution, rounds, privacy, reset and navigation checked")
	quit(int(failed))
