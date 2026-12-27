extends "res://tests/MenuCheck.gd"

const Move = preload("res://scripts/ShowMove.gd")


func tap(item: Control) -> void:
	var center := item.get_global_rect().get_center()
	click(roundi(center.x), roundi(center.y))


func check_background() -> void:
	var portrait := menu.home.hero
	check(
		(
			portrait.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and portrait.viewport.gui_disable_input
		),
		"Interactive menu portrait"
	)
	var angle := portrait.yaw
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(770, 350)
	root.push_input(down, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = Vector2(890, 350)
	drag.relative = Vector2(120, 0)
	root.push_input(drag, true)
	down.pressed = false
	root.push_input(down, true)
	check(
		not portrait.dragging and not portrait.touched and portrait.yaw == angle,
		"Pointer moved the menu model"
	)
	var saved := portrait.costume
	var sample := saved.copy()
	portrait.costume = sample
	for i in Move.COUNT:
		sample.greeting = i
		sample.celebration = i
		for victory in [false, true]:
			var time := Move.INTRO + 2.2 + Move.WIN * .6 if victory else .55 + Move.INTRO * .5
			portrait.perform(time)
			check(
				(
					portrait.playing == i + (Move.COUNT if victory else 0)
					and portrait.gesture.weight > .98
				),
				"Missing selected move"
			)
			for bone in portrait.model.get_children():
				check(bone.transform.is_finite(), "Invalid menu skeleton")
				if bone.name.begins_with("Foot"):
					check(bone.transform == portrait.rest[bone.name], "Menu foot slid")
	portrait.costume = saved
	portrait.perform(0.)
	check(portrait.gesture.weight == 0., "Missing idle interval")


func run() -> void:
	await start()
	check_background()
	var g = stage.garage
	tap(menu.home.items[1])
	check(g.visible and g.assembly.visible and not g.records.visible, "Assembly tab")
	tap(g.slots[0].button)
	tap(g.diagnostics)
	check(g.detail_page.visible and not g.model_page.visible, "Diagnostics")
	tap(g.forecast_button)
	check(g.forecast_page.visible and not g.detail_page.visible, "Forecast")
	check(g.forecast_rows[0].text == g.forecast_rows[5].text, "No-change comparison")
	tap(g.forecast_button)
	check(g.model_page.visible and not g.forecast_page.visible, "Return to parts")
	tap(g.diagnostics)
	press(KEY_ESCAPE)
	check(g.visible and g.overview.visible and not g.fitting.visible, "Back from diagnostics")
	tap(g.sections[2])
	var panel = g.presentation
	check(
		panel.visible and panel.host.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Animation player"
	)
	tap(panel.buttons[Move.BOW])
	tap(panel.buttons[Move.CROWD])
	click(966, 626)
	check(
		not panel.visible and g.kit.greeting == Move.BOW and g.kit.celebration == 3, "Picked moves"
	)
	g.rename_robot("Литейщик")
	tap(g.sections[1])
	tap(g.record_buttons[9])
	check(g.records.visible and g.load_button.disabled and not g.apply_button.visible, "Free slot")
	tap(g.save_button)
	check(g.archive[9].kit.title == "Литейщик", "Archive write")
	press(KEY_ESCAPE)
	check(g.visible and g.assembly.visible, "Back from library")
	g.rename_robot("Дубль")
	tap(g.sections[1])
	check(
		g.kit.title == "Дубль" and g.record_preview.text.contains("Литейщик"),
		"Browsing replaced draft"
	)
	tap(g.save_button)
	tap(g.record_buttons[8])
	tap(g.record_buttons[9])
	check(
		g.confirm_action == "" and g.archive[9].kit.title == "Литейщик",
		"Overwrite without confirmation"
	)
	tap(g.load_button)
	check(g.assembly.visible and g.kit.title == "Литейщик", "Load into draft")
	tap(g.apply_button)
	check(
		menu.home.hero.costume.greeting == Move.BOW and menu.home.hero.costume.celebration == 3,
		"Home did not update"
	)
	stage.free()
	await start()
	check(
		menu.home.hero.costume.greeting == Move.BOW and menu.home.hero.costume.celebration == 3,
		"Lost gestures after restart"
	)
	stage.free()
	for suffix in ["", ".garage"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print(
		"Garage navigation, archive preview, gesture selection, input isolation and persistence checked"
	)
	quit(1 if failed else 0)
