extends "res://tests/MenuCheck.gd"

const Program = Loadout.Program
const Editor = preload("res://scripts/ChipEditor.gd")


func check_list(pick: OptionButton, source: Array) -> void:
	check(pick.item_count == source.size(), "Missing choices")
	var previous := ""
	for index in pick.item_count:
		var id := pick.get_item_id(index)
		var title := pick.get_item_text(index)
		var key := title.trim_prefix("≈ ").to_lower().replace("ё", "е")
		check(
			key >= previous and title == source[id] and pick.get_item_index(id) == index,
			"Wrong mapping: " + title
		)
		previous = key


func run() -> void:
	await start()
	press(KEY_C)
	var e: Editor = stage.editor
	e.show_page(true)
	check_list(e.sensor_pick, Program.SENSORS)
	check_list(e.extra_sensor, Program.SENSORS)
	check_list(e.action_pick, Program.ACTIONS)
	for id in Program.ACTIONS.size():
		e.action_pick.item_selected.emit(e.action_pick.get_item_index(id))
		check(
			e.program.slots[0].action == id and e.action_pick.get_selected_id() == id,
			"Wrong action ID"
		)
	e.open_series()
	check_list(e.series.steps[0].action, Program.ACTIONS)
	e.series.hide()
	e.show_page(true, true)
	for index in [8, 42]:
		e.focus_slot(index)
		e.routing[0].item_selected.emit(4)
	e.focus_slot(2)
	var initial := e.program.data()
	for index in [8, 42, 8]:
		e.state_jumps[3].pressed.emit()
		check(
			e.focused == index and e.rows[index].grip.is_visible_in_tree(),
			"Navigation between pages"
		)
	check(e.program.data() == initial, "Navigation edited chip")
	e.rename_state("Авангард", 3)
	check(
		e.routing[0].get_item_text(4) == "4 · Авангард" and e.program.slots[8].state == 4,
		"State renumbered"
	)
	stage.free()
	print("Alphabetical lists, action IDs, links and engineer navigation checked")
	quit(int(failed))
