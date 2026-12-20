# godot --headless --fixed-fps 120 --script tests/LocalDuelCheck.gd
extends SceneTree

const Menu = preload("res://scripts/MatchMenu.gd")
const Roster = Menu.Roster
const Loadout = Roster.Loadout
const Phase = preload("res://scripts/Referee.gd").Phase
var stage
var menu: Menu
var failed := false
var path := "user://duel_%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev)


func click(item: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = item.get_global_rect().get_center()
	ev.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev, true)


func configure() -> void:
	press(KEY_P)
	check(menu.duel and not stage.training and menu.start.disabled, "Duel entry")
	press(KEY_G)
	press(KEY_C)
	press(KEY_SPACE)
	check(
		menu.visible and not stage.editor.visible and not stage.garage.visible,
		"Opened locked lobby"
	)
	var second: Dictionary = menu.fighters()[1].data()
	press(KEY_1)
	var rounds: int = stage.rounds
	press(KEY_N)
	check(rounds == stage.rounds, "Private edit changed agreed rules")
	press(KEY_LEFT)
	check(menu.fighters()[0].kit.title == "Клёпка", "Last archive slot")
	press(KEY_G)
	var g = stage.garage
	g.show_profile(1)
	check(
		g.selected == 0 and not g.tabs[1].visible and not g.save_button.visible, "Garage isolation"
	)
	g.rename_robot("Азимут")
	g.pick_model(3)
	g.library.select(9)
	g.delete_record()
	g.delete_record()
	g.accept_build(true)
	var editor = stage.editor
	editor.select_robot(1)
	check(editor.selected == 0 and not editor.tabs[1].visible, "Tactics tab")
	editor.use_preset(3)
	editor.confirm()
	press(KEY_SPACE)
	check(menu.start.disabled and menu.fighters()[1].data() == second, "Second seat changed")
	check(
		not menu.cards[0].main.visible and menu.cards[0].select.tooltip_text.is_empty(),
		"Public stats"
	)
	click(menu.cards[1].edit)
	check(menu.duel.editing == 1 and not menu.cards[0].edit.visible, "Mouse selection")
	press(KEY_LEFT)
	press(KEY_G)
	check(g.selected == 1 and not g.tabs[0].visible, "Second seat garage")
	g.rename_robot("Оникс")
	g.accept_build(false)
	press(KEY_SPACE)
	var first: Dictionary = menu.fighters()[0].data()
	press(KEY_1)
	press(KEY_RIGHT)
	press(KEY_ESCAPE)
	check(menu.fighters()[0].data() == first and menu.duel.can_start(), "Cancel lost edits")
	click(menu.swap_action)
	check(menu.duel.order == [1, 0] and menu.fighters()[1].data() == first, "Lobby swap")
	press(KEY_1)
	check(menu.duel.editing == 1, "Seat identity after swap")
	press(KEY_ESCAPE)
	stage.rounds = 2
	stage.length_index = stage.B.ROUND_LENGTHS.find(10)
	click(menu.start)
	check(not paused and stage.judge.phase == Phase.INTRO, "Launch")
	check(
		stage.names == ["И2 · Оникс", "И1 · Азимут"] and stage.tape.names == stage.names,
		"Ring names"
	)
	check(stage.installed == [5, 3] and stage.profiles[1].data() == first, "Wrong program")
	check(stage.bots[0].kit.models[0] == 0 and stage.bots[1].kit.models[0] == 3, "Kit aliasing")


func corners() -> void:
	for tick in 20:
		await physics_frame
	check(not stage.panels[0].panel.visible and not stage.panels[1].panel.visible, "Diagnostic HUD")
	var judge = stage.judge
	var panel = stage.corner
	judge.phase = Phase.FIGHT
	for bot in stage.bots:
		bot.faults = {&"ArmL": true, &"ArmR": true}
	await physics_frame
	check(stage.service.visible and stage.service.rows.size() == 2, "Simultaneous emergency")
	for btn in stage.service.selection:
		check(not btn.text.contains("HP"), "Emergency leaked health")
	press(KEY_2)
	press(KEY_3)
	press(KEY_SPACE)
	check(
		stage.bots[0].working(&"ArmR") and stage.bots[1].working(&"ArmL"),
		"Emergency lost drive choices"
	)
	stage.bots[1].apply_damage(&"Torso", 20)
	judge.bell()
	stage.start_walk()
	stage.finish_walk()
	for tick in 15:
		await physics_frame
	check(
		paused and panel.waiting and judge.corner_left == 60. and panel.timer.text == "01:00",
		"Timer ran during handoff"
	)
	press(KEY_SPACE)
	check(panel.controls[1].visible and not panel.controls[0].visible, "Wrong first coach")
	var hp: int = panel.plans[1].health.Torso
	click(panel.boards[1].rows.Torso.five)
	panel.select_chip(panel.plans[1].choices()[1], 1)
	check(panel.plans[1].health.Torso == hp + 5, "Mouse repair at shifted board")
	press(KEY_SPACE)
	check(
		panel.waiting and panel.player == 1 and not panel.controls[1].visible, "First plan exposed"
	)
	click(panel.handoff_button)
	check(
		panel.controls[0].visible and not panel.controls[1].visible and judge.corner_left == 60.,
		"Second timer"
	)
	panel.open_modules(0)
	judge.corner_left = .005
	for tick in 4:
		await physics_frame
	check(
		not paused and judge.phase == Phase.INTRO and not panel.module_panel.visible,
		"Timeout in modules"
	)
	check(stage.bots[1].hp.Torso == hp + 5 and stage.installed[1] != 3, "Lost corner edits")
	judge.finish(1, "Test")
	stage.show_decision()
	press(KEY_F)
	check(stage.replay.visible and stage.replay.tape.names[1] == "И1 · Азимут", "Replay owner")
	press(KEY_ESCAPE)
	press(KEY_C)
	check(not stage.editor.visible, "Post-match editor leak")
	press(KEY_X)
	check(
		stage.names == ["И1 · Азимут", "И2 · Оникс"] and stage.installed == [3, 5],
		"Swapped rematch"
	)
	check(
		stage.bots[0].hp == stage.bots[0].capacity and stage.judge.round_number == 1,
		"Rematch did not reset"
	)
	press(KEY_P)
	press(KEY_R)
	check(menu.visible and menu.duel.can_start() and not stage.match_paused, "Paused return")
	press(KEY_SPACE)
	stage.judge.finish(0, "Test")
	stage.show_decision()
	press(KEY_SPACE)
	check(stage.judge.phase == Phase.INTRO and stage.installed == [3, 5], "Standard rematch")
	press(KEY_R)
	press(KEY_ESCAPE)
	press(KEY_T)
	check(
		stage.training and not menu.duel and menu.roster.selection == [0, 0],
		"Duel carried to training"
	)
	press(KEY_G)
	check(
		stage.garage.tabs[1].visible and stage.garage.save_button.visible, "Garage remained locked"
	)
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	stage.judge.bell()
	stage.start_walk()
	stage.finish_walk()
	check(
		panel.controls[0].visible and panel.controls[1].visible and not panel.waiting,
		"Shared corner broken"
	)


func run() -> void:
	var pair := [Roster.preset(1), Roster.preset(3)]
	Loadout.save_pair(pair, path)
	var archive := []
	archive.resize(10)
	archive[9] = Roster.preset(0).data()
	Loadout.write_data(archive, path + ".garage")
	var saved := FileAccess.get_file_as_string(path)
	var library := FileAccess.get_file_as_string(path + ".garage")
	stage = load("res://scenes/Main.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	menu = stage.menu
	await process_frame
	configure()
	await corners()
	check(
		(
			saved == FileAccess.get_file_as_string(path)
			and library == FileAccess.get_file_as_string(path + ".garage")
		),
		"Saved data overwritten"
	)
	stage.free()
	for suffix in ["", ".garage", ".match"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print(
		"Local PvP, seat isolation, side swaps, coach timers, rematches, replay and solo return checked"
	)
	quit(1 if failed else 0)
