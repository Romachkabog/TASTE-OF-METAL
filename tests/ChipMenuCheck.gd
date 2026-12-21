extends "res://tests/MenuCheck.gd"

const Rack = Loadout.Rack
const Editor = preload("res://scripts/ChipEditor.gd")


func tap(item: Control) -> void:
	var center := item.get_global_rect().get_center()
	click(roundi(center.x), roundi(center.y))


func check_pack(e: Editor) -> void:
	var p := e.selected_profile
	var ids := p.pack()
	for i in ids.size():
		var free := p.cpu() - p.make_chip(ids[i]).load_mhz(p.modules)
		check(e.pack_budget[i].text == e.balance_text(free), "Wrong chip budget")
		check(e.pack_picks[i].selected == ids[i], "Wrong chip selection")
		check(
			e.pack_picks[i].get_item_text(ids[i]).contains(e.balance_text(free)),
			"Missing dropdown forecast"
		)
	check(e.pack_stances[2].disabled == (ids.size() == 2), "Memory slot state")


func check_modules(e: Editor) -> void:
	var p := e.selected_profile
	tap(e.modules_tab)
	var panel = e.module_panel
	var original := p.modules.slots.duplicate()
	for id in [Rack.ECO, Rack.MEMORY]:
		var expected: int = panel.projected_free(id)
		var idx: int = panel.choices().find(id)
		check(panel.catalogue[idx].cost.text.contains(e.balance_text(expected)), "Card forecast")
		tap(panel.catalogue[idx].button)
		check(panel.draft.slots[0] == id, "Module not selected")
		check(
			p.cpu() - p.make_chip().load_mhz(panel.draft) == expected,
			"Incorrect replacement forecast"
		)
		check(panel.summary.text.contains(e.balance_text(expected)), "Rack budget")
	check(p.modules.slots == original, "Preview modified active modules")
	click(935, 620)
	check(p.pack().size() == 3, "Memory not applied")
	check_pack(e)


func run() -> void:
	await start()
	press(KEY_C)
	var e: Editor = stage.editor
	check(e.gallery.is_visible_in_tree(), "Missing loadout")
	var p := e.selected_profile
	var ids := p.pack()
	check_pack(e)
	tap(e.pack_stances[1])
	check(e.stances.visible and e.stances.chip_id == ids[1], "Wrong reserve stance")
	tap(e.stances.choices[1])
	click(935, 620)
	check(
		p.pack() == ids and p.make_chip(ids[1]).stance.kind == 1, "Reserve reordered or not saved"
	)
	check_modules(e)
	tap(e.editor_tab)
	check(e.builder.visible and e.inspector.visible, "Missing editor")
	tap(e.personal_tabs[2])
	var original := e.program.copy()
	for i in e.program.slots.size():
		e.program.slots[i] = e.program.slots[0].duplicate(true)
	e.refresh()
	check(
		e.speed.text.begins_with("Перегрузка") and e.load_label.text.contains("мс"),
		"No overload warning"
	)
	p.designs[2] = original
	tap(e.personal_tabs[0])
	tap(e.engineer_tab)
	check(e.engineer.is_visible_in_tree(), "Missing engineer")
	tap(e.tactic_tab)
	tap(e.series_button)
	var saved := e.program.data().duplicate(true)
	e.series.example(0)
	check(e.series.visible and e.program.data() == saved, "Series changed before assignment")
	var forecast := e.series.forecast.text
	click(935, 620)
	check(e.program.slots[0].combo > 0 and forecast.contains(e.speed.text), "Combo forecast")
	tap(e.reserve_button)
	check(p.choice == ids[0] and p.pack()[1] == Loadout.CUSTOM, "Wrong personal reserve")
	tap(e.gallery_tab)
	check_pack(e)
	var result := p.pack()
	tap(e.apply_button)
	stage.free()
	await start()
	press(KEY_C)
	e = stage.editor
	check(e.selected_profile.pack() == result, "Lost reserve on restart")
	check(e.selected_profile.make_chip(ids[1]).stance.kind == 1, "Lost stance on restart")
	check_pack(e)
	stage.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Chip loadout, stances, modules, combination forecast and reserve save checked")
	quit(1 if failed else 0)
