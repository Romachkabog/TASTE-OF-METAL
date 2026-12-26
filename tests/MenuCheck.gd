extends SceneTree

const Site = preload("res://scripts/Workshop.gd").Site
const Menu = preload("res://scripts/MatchMenu.gd")
const Roster = Menu.Roster
const Loadout = Roster.Loadout
const Ref = preload("res://scripts/Referee.gd")
var path := "user://lobby_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var stage
var menu: Menu
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func press(key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.shift_pressed = shift
	for down in [true, false]:
		event.pressed = down
		root.push_input(event)


func click(x: int, y: int) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = Vector2(x, y)
	ev.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		ev.pressed = down
		root.push_input(ev, true)


func start() -> void:
	stage = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	menu = stage.menu
	await process_frame
	check(
		paused and menu.home.is_visible_in_tree() and not menu.setup.visible,
		"Menu missing at startup"
	)


func presets() -> void:
	var rival := Roster.preset(2)
	check(rival.kit.title == "Клепальщик" and rival.kit.total() == 114., "Workshop middleweight")
	check(menu.home.hero.model.has_node("Torso/Torso_Patch"), "Missing home Riveter")
	check(menu.home.hero.model.find_child("Mask", true, false) != null, "Missing home mask")
	var chips := []
	for i in Roster.PRESETS.size():
		var p := Roster.preset(i)
		check(
			p.choice not in chips and p.pack().size() == 2, "Overlapping presets or wrong reserve"
		)
		chips.append(p.choice)
		check(
			p.modules.cost() > 0 and p.make_chip().load_mhz(p.modules) <= p.cpu(),
			"Invalid CPU budget"
		)
		check(p.modules.slots == Loadout.decode(p.data()).modules.slots, "Invalid preset module")
		p.kit.models[0] = 99
		check(Roster.preset(i).kit.models[0] != 99, "Shared preset")


func check_plates(site: int) -> void:
	var home := menu.home
	check(home.Steel.site == site, "In-game controls still use the previous workshop")
	var expected: Shader = [home.Steel.SURFACE, home.GYM_PLATE, home.LEAGUE_PLATE][site]
	var accent: Color = [home.ORANGE, home.VERMILION, home.ICE][site]
	check(
		home.current_site == site and home.accent == accent, "Label style does not match the room"
	)
	check(
		home.masthead.material.get_shader_parameter("gym") == (site == Site.GYM),
		"Wrong title treatment"
	)
	var popup := stage.editor.action_pick.get_popup() as PopupMenu
	popup.about_to_popup.emit()
	var hover := popup.get_theme_stylebox("hover") as StyleBoxFlat
	check(hover.border_color == home.Steel.accent(), "Stale editor popup theme")
	stage.replay.style_dialog()
	var dialog := stage.replay.file.theme.get_stylebox("hover", "Button") as StyleBoxFlat
	check(dialog.border_color == hover.border_color, "Export dialog theme mismatch")
	for mat in home.plates + home.site_plates:
		check(mat.shader == expected, "Menu or workshop plate has the wrong shader")


func navigation() -> void:
	var home := menu.home
	check(home.active_count == 7, "Missing main menu action")
	check(home.current_site == 0, "Factory not selected by default")
	check_plates(Site.MILL)
	var original := home.hero.room
	press(KEY_LEFT)
	check(
		home.current_site == 2 and not is_instance_valid(original),
		"Workshop did not wrap or unload"
	)
	check_plates(Site.LAB)
	click(1019, 48)
	check_plates(Site.MILL)
	check(home.current_site == 0, "Mouse workshop switch")
	press(KEY_RIGHT)
	check(home.current_site == 1 and home.site_label.text == "ПОДПОЛЬЕ", "Wrong gym name")
	check_plates(Site.GYM)
	var target := home.hero.destination
	press(KEY_R)
	check(home.hero.destination != target, "Replay camera not framed")
	press(KEY_ESCAPE)
	home.focus_item(0)
	press(KEY_UP)
	press(KEY_ENTER)
	check(home.section == home.Page.EXIT and home.selected == 0, "Exit needs confirmation")
	press(KEY_ESCAPE)
	press(KEY_R)
	check(home.active_count == 1 and not stage.replay.visible, "Empty replay state")
	press(KEY_ESCAPE)
	click(148, 536)
	check(home.section == home.Page.SETTINGS, "Settings by mouse")
	for i in 3:
		click(148, 396 + i * 58)
	check(not home.motion and not home.hero.is_processing(), "Reduced motion")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	check(home.section == home.Page.SETTINGS, "Return to last category")
	press(KEY_ESCAPE)
	click(150, 270)
	click(150, 452)
	check(menu.duel != null and menu.setup.visible, "PvP via fight page")
	press(KEY_ESCAPE)
	click(150, 430)
	check(stage.training and menu.setup.visible, "Training by mouse")
	press(KEY_ESCAPE)


func garage() -> void:
	press(KEY_G)
	check(stage.garage.visible, "Garage from home")
	check(
		stage.garage.preview.room.accent == menu.home.hero.room.accent, "Garage location mismatch"
	)
	stage.garage.rename_robot("Молот")
	stage.garage.pick_model(4)
	stage.garage.select_record(9)
	stage.garage.store_record()
	stage.garage.accept_build(false)
	check(
		Loadout.load_pair(path)[0].kit.title == "Молот" and menu.nameplate.text == "МОЛОТ",
		"Home did not refresh"
	)
	press(KEY_C)
	check(stage.editor.visible, "Editor from home")
	stage.editor.use_preset(3)
	press(KEY_ESCAPE)
	check(not stage.editor.visible and stage.loadouts[0].choice == 0, "Cancel applied chip")
	click(150, 270)
	click(150, 396)
	check(menu.setup.visible and menu.cards[1].select.item_count == 8, "Missing saved fighter")
	press(KEY_LEFT)
	check(
		menu.roster.selection[1] == 16 and menu.fighters()[1].kit.title == "Молот", "Sparse library"
	)
	var file := FileAccess.get_file_as_string(path + ".garage")
	press(KEY_G)
	stage.garage.show_profile(1)
	stage.garage.rename_robot("Гость")
	stage.garage.accept_build(true)
	check(stage.editor.visible and stage.editor.selected == 1, "Garage to editor lost corner")
	stage.editor.use_preset(1)
	stage.editor.confirm()
	check(
		menu.fighters()[1].choice == 1 and menu.fighters()[1].kit.title == "Гость",
		"Guest edits lost"
	)
	check(file == FileAccess.get_file_as_string(path + ".garage"), "Roster mutated archive")
	var saved: Loadout = Loadout.load_pair(path)[1]
	check(saved.kit.title.is_empty() and saved.choice == 2, "Guest overwrote home robot")
	press(KEY_RIGHT)
	check(menu.fighters()[1].kit.title.is_empty(), "Home not restored")
	press(KEY_LEFT)
	check(
		menu.fighters()[1].kit.title == "Молот" and menu.fighters()[1].choice == 0,
		"Guest leaked into slot"
	)
	press(KEY_ESCAPE)
	check(menu.home.visible and menu.nameplate.text == "МОЛОТ", "Return to home")


func bout() -> void:
	press(KEY_SPACE)
	press(KEY_RIGHT, true)
	check(menu.roster.selection[0] == 1, "First corner keys")
	menu.shuffle_rival()
	check(menu.roster.selection[1] not in [0, 1, 16], "Random rival repeated")
	menu.selected(3, 0)
	var card = menu.cards[0]
	check(card.select.text.begins_with("Клепальщик"), "Free fight name")
	check(card.portrait.model.has_node("Torso/Torso_Patch"), "Free fight chest")
	check(card.portrait.model.find_child("Mask", true, false) != null, "Free fight mask")
	menu.selected(5, 0)
	menu.selected(2, 1)
	for i in 2:
		press(KEY_N, true)
	for i in 3:
		press(KEY_T)
	press(KEY_V)
	check(
		stage.rounds == 1 and not stage.dock.visible and menu.rules[1].text == "10 с",
		"Match format"
	)
	click(814, 608)
	await process_frame
	check(not paused and not menu.visible and stage.judge.phase == Ref.Phase.INTRO, "Launch failed")
	check(stage.names == ["Барон", "Игла"] and stage.installed == [3, 4], "Wrong contestants")
	check(
		stage.tape.names == stage.names and not stage.tape.dock and stage.judge.round_seconds == 10,
		"Recording setup"
	)
	var home_data := FileAccess.get_file_as_string(path)
	# Include both introductions, the walk to the corners and the victory shot.
	for i in 4300:
		await physics_frame
		if stage.service.visible:
			press(KEY_SPACE)
		if stage.judge.phase == Ref.Phase.FINISHED and not stage.celebration:
			break
	check(stage.scorecard.visible and stage.replay.tape != null, "Missing result")
	press(KEY_F)
	check(stage.replay.visible and paused, "Replay inaccessible")
	press(KEY_ESCAPE)
	check(not paused and not stage.replay.visible, "Exit replay")
	press(KEY_SPACE)
	check(
		stage.judge.phase == Ref.Phase.INTRO and stage.names == ["Барон", "Игла"],
		"Rematch lost lineup"
	)
	press(KEY_P)
	press(KEY_R)
	check(
		menu.setup.is_visible_in_tree() and paused and not stage.match_paused, "Abort while paused"
	)
	check(menu.roster.selection == [5, 2] and not stage.dock.visible, "Return lost choices")
	check(home_data == FileAccess.get_file_as_string(path), "Match rewrote saved pair")
	press(KEY_ESCAPE)
	press(KEY_R)
	check(menu.home.active_count == 3, "Aborted rematch lost the last replay")
	for best in [false, true]:
		click(150, 454 if best else 396)
		check(stage.replay.visible and stage.replay.from_home and paused, "Replay from home")
		check(
			(stage.replay.clip >= 0) == best and stage.replay.tape.names == ["Барон", "Игла"],
			"Wrong archive"
		)
		press(KEY_ESCAPE)
		check(
			menu.home.is_visible_in_tree() and paused and not stage.replay.tape,
			"Replay exit leaked into live game"
		)
	press(KEY_ESCAPE)


func run() -> void:
	await start()
	presets()
	navigation()
	garage()
	await bout()
	stage.free()
	check(not paused, "Exit left tree paused")
	await start()
	for option in ["motion", "music", "sound"]:
		check(not menu.home.enabled_option(option), "Menu settings not restored")
	check(not stage.replay.last_match, "Replays should be session local")
	check_plates(Site.GYM)
	press(KEY_LEFT)
	check(
		menu.home.current_site == 0 and not menu.home.hero.is_processing(), "Static workshop switch"
	)
	press(KEY_SPACE)
	check(
		menu.roster.selection == [0, 0] and menu.fighters()[0].kit.title == "Молот",
		"Guest restored instead of garage"
	)
	check(
		stage.rounds == 1 and menu.rules[1].text == "10 с" and not stage.dock.visible,
		"Format not saved"
	)
	press(KEY_ESCAPE)
	menu.home.change_site(-1)
	check_plates(Site.LAB)
	stage.free()
	var legacy := ConfigFile.new()
	legacy.set_value("match", "seconds", 60)
	legacy.save(path + ".match")
	await start()
	check_plates(Site.LAB)
	check(Menu.B.ROUND_LENGTHS[stage.length_index] == 60., "Integer duration lost on import")
	stage.free()
	for suffix in ["", ".garage", ".match", ".menu"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print(
		"Main menu, six presets, library, edits, free fight, rematch, replay and saved format checked"
	)
	quit(1 if failed else 0)
