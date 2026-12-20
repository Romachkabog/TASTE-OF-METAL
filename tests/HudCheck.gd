extends SceneTree
var failed := false


func _initialize():
	call_deferred("run")


func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failed = true


func press(key: Key):
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev)


func run():
	var s = load("res://scenes/Main.tscn").instantiate()
	s.save_path = "user://hud_%d.json" % OS.get_process_id()
	root.add_child(s)
	current_scene = s
	await process_frame
	for practice in [false, true]:
		press(KEY_T if practice else KEY_SPACE)
		press(KEY_SPACE)
		s.judge.phase = s.Phase.FIGHT
		s.judge.record_hit(0, 77)
		s.last_hit = "Урон 77"
		s.last_time = 1.
		for n in 5:
			await physics_frame
		s.update_board()
		check(s.panels[0].panel.visible == practice and s.training == practice, "Wrong diagnostics")
		check(s.scores[0].text != "77" and s.callout.text.contains("77") == practice, "Live leak")
		press(KEY_P)
		check(s.panels[1].panel.visible == practice and paused, "Pause")
		press(KEY_P)
		s.rig.apply_damage(&"ArmL", 13)
		s.rig.cpu_heat = 42.
		for n in 6:
			await physics_frame
		s.judge.finish(0, "Test")
		s.show_decision()
		s.skip_show()
		var r = s.replay
		r.play(false)
		check(not r.analysis[0].visible, "Not cinematic")
		press(KEY_A)
		r.seek(s.tape.board.size() - 1)
		check(
			(
				r.analysis[0].visible
				and r.analysis[0].text.contains("13 HP")
				and r.analysis[0].text.contains("42.0%")
			),
			"Wrong analytics"
		)
		r.seek(0)
		check(
			r.analysis[0].text.contains("0 HP") and not r.analysis[0].text.contains("13 HP"),
			"Seek stale"
		)
		press(KEY_ESCAPE)
		r.play(true)
		check(not r.analysis[0].visible, "Highlight leaked")
		press(KEY_ESCAPE)
		press(KEY_R)
		press(KEY_ESCAPE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.save_path + ".match"))
	print("HUD, pause, analytics and seeking checked")
	quit(int(failed))
