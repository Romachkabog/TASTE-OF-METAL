extends "res://scripts/GarageStyle.gd"

signal applied(pair: Array, edit_chip: bool)
signal cancelled

const Forecast = preload("res://scripts/SeriesForecast.gd")
const Kit = preload("res://scripts/RobotKit.gd")
const Preview = preload("res://scripts/AssemblyPreview.gd")
const DEFAULTS := ["Янтарь", "Рубин"]
var pair: Array
var selected := 0
var owner_side := -1
var save_button: Button
var apply_button: Button
var part := 0
var path: String
var archive: Array = []
var temporary := [false, false]
var confirm_action := ""
var tabs: Array[Button] = []
var slots: Array[Dictionary] = []
var options: Array[Dictionary] = []
var metrics: Array[Label] = []
var rates: Array[Label] = []
const SERIES_TINT := [Color("#f1b862"), Color("#74d0ff")]
var presentation := preload("res://scripts/ShowPanel.gd").new()
var preview := Preview.new()
var exhibit := preload("res://scripts/RiveterPanel.gd").new()
var exhibit_button: Button
var phantom_button: Button
var baron_button: Button
var klepka_button: Button
var igla_button: Button
var grom_button: Button
var callsign := LineEdit.new()
var selected_record := 0
var part_title: Label
var status: Label
var chip: Button
var hint: Label
var load_button: Button
var remove_button: Button
var kit: Kit:
	get:
		return pair[selected].kit

var assembly: Control
var records: Control
var sections: Array[Button] = []
var record_buttons: Array[Button] = []
var location_id := 0
var record_title: Label
var record_details: Label
var record_preview: Label
var detail_page: Control
var model_page: Control
var diagnostics: Button
var forecast_button: Button
var forecast_page: Control
var forecast_rows: Array[Label] = []
var forecast_note: Label
var modules: Button
var back: Button
var overview: Control
var fitting: Control
var original: Loadout
var hover := -1
var expanded := true
var mode: Button
var paint_button: Button
var accept_part: Button
var related: Button
var angles: Array[Button] = []
var summary: Label
var delta: Label
var return_slot := 0


func _ready() -> void:
	prepare_style()
	heading("ГАРАЖ", Rect2(62, 12, 164, 54), 29)
	for i in 3:
		var b := action(
			["СБОРКА", "БИБЛИОТЕКА", "АНИМАЦИИ"][i],
			Rect2(229 + i * 165, 15, 158, 48),
			switch_section.bind(i)
		)
		b.add_theme_font_override("font", heading_font)
		sections.append(b)
	for i in 2:
		tabs.append(
			action(DEFAULTS[i].to_upper(), Rect2(795 + 142 * i, 17, 134, 44), show_profile.bind(i))
		)
	place(preview, Rect2(292, 98, 474, 437))
	visibility_changed.connect(release_preview)
	assembly = page()
	overview = page()
	overview.reparent(assembly)
	overview.draw.connect(draw_links)
	preview.projected.connect(overview.queue_redraw)
	preview.pointed.connect(point)
	preview.picked.connect(pick_slot)
	preview.mouse_exited.connect(point.bind(-1))
	mount = overview
	for i in Kit.LABELS.size():
		var left := i == Kit.HEAD or (i >= 2 and i % 2 == 1)
		var x := 24 if left else 824
		var y := 153 + floori(i / 2.) * 77
		var cell := action("", Rect2(x, y, 252, 46), pick_slot.bind(i))
		cell.accessibility_name = Kit.LABELS[i]
		cell.focus_mode = FOCUS_ALL
		cell.mouse_entered.connect(point.bind(i))
		cell.focus_entered.connect(point.bind(i))
		cell.mouse_exited.connect(point.bind(-1))
		cell.focus_exited.connect(point.bind(-1))
		var title := label(Kit.LABELS[i], Rect2(x + 12, y, 122, 46), 15, PAPER)
		var value := label("", Rect2(x + 134, y, 106, 46), 14, ASH)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slots.append({"button": cell, "title": title, "value": value})
	callsign.max_length = 16
	callsign.add_theme_stylebox_override("normal", box(TILE, BORDER, 2))
	callsign.text_changed.connect(rename_robot)
	place(callsign, Rect2(24, 94, 252, 39))
	callsign.tooltip_text = "Имя робота, до 16 символов"
	igla_button = action("Игла", Rect2(284, 94, 89, 39), open_exhibit.bind(1), true)
	grom_button = action("Гром", Rect2(378, 94, 89, 39), open_exhibit.bind(5), true)
	klepka_button = action("Клёпка", Rect2(644, 94, 93, 39), open_exhibit.bind(0), true)
	exhibit_button = action("Клепальщик", Rect2(742, 94, 134, 39), open_exhibit, true)
	phantom_button = action("Фантом", Rect2(881, 94, 98, 39), open_exhibit.bind(3), true)
	baron_button = action("Барон", Rect2(984, 94, 92, 39), open_exhibit.bind(4), true)
	summary = label("", Rect2(292, 593, 415, 24), 14, ORANGE)
	mode = action("", Rect2(24, 534, 252, 41), toggle_mode)
	modules = action("Модули", Rect2(824, 534, 252, 41), open_modules)
	toggle_mode(false)
	fitting = page()
	fitting.reparent(assembly)
	mount = fitting
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", box(Color("#121519f5"), BORDER, 4))
	place(plate, Rect2(765, 87, 329, 496))
	plate.mouse_filter = MOUSE_FILTER_STOP
	heading("ПРИМЕРКА", Rect2(229, 15, 235, 48), 20, ORANGE)
	delta = label("", Rect2(483, 15, 596, 48), 16)
	delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	paint_button = action("", Rect2(24, 103, 254, 44), cycle_finish)
	related = action("", Rect2(24, 103, 254, 44), swap_part)
	for i in 3:
		angles.append(action(
			["Вся рука", "Плечо", "Предплечье"][i],
			Rect2(24, 155 + 50 * i, 204, 42), inspect_arm.bind(i)
		))
	accept_part = action("ПРИМЕНИТЬ", Rect2(889, 604, 187, 48), finish.bind(true), true)
	model_page = Control.new()
	place(model_page, Rect2(783, 92, 293, 309))
	mount = model_page
	part_title = heading("", Rect2(0, 0, 293, 32), 19)
	for i in 2:
		var col := heading(["ЦЕХ", "ЛИГА"][i], Rect2(i * 150, 36, 143, 23), 14, SERIES_TINT[i])
		col.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 6:
		var x := 150 * (i % 2)
		var y := 65 + 65 * floori(i / 2.)
		var cell := action("", Rect2(x, y, 143, 58), pick_model.bind(i))
		var title := label("", Rect2(x + 10, y + 3, 130, 27), 16)
		var info := label("", Rect2(x + 10, y + 29, 131, 24), 12, ASH)
		options.append({"button": cell, "title": title, "info": info})
	hint = label("", Rect2(0, 255, 293, 36), 14, ASH)
	mount = fitting
	detail_page = Control.new()
	place(detail_page, Rect2(783, 92, 293, 309))
	mount = detail_page
	heading("ДИАГНОСТИКА", Rect2(0, 0, 291, 32), 19)
	for i in 3:
		var y := 30 + i * 43
		label(
			[
				"Нагрев ЦПУ за нокдаун",
				"Отказ руки за действие  •  Л / П",
				"Отказ ноги за действие  •  Л / П"
			][i],
			Rect2(0, y, 293, 26),
			14,
			ASH
		)
		rates.append(label("", Rect2(0, y + 22, 293, 27), 17, PAPER))
	label("Риск отказа при полной прочности", Rect2(0, 161, 293, 22), 13, ASH)
	mount = fitting
	for i in 8:
		var y := (388 + i * 27) if i < 3 else (183 + (i - 3) * 22)
		if i >= 3:
			mount = detail_page
		label(
			["Масса", "Прочность", "Нагрузка ЦПУ", "Темп шага", "Макс. удар Л / П", "Аккумулятор", "Плечи Л / П", "Ноги Л / П"][i],
			Rect2(784 if i < 3 else 0, y, 134, 25),
			15,
			ASH
		)
		var stat := label("", Rect2(910 if i < 3 else 127, y, 164, 25), 15)
		stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		metrics.append(stat)
	mount = fitting
	diagnostics = action("", Rect2(783, 503, 151, 48), toggle_stats)
	forecast_button = action("Прогноз", Rect2(941, 503, 135, 48), toggle_forecast)
	forecast_page = Control.new()
	place(forecast_page, Rect2(783, 92, 293, 293))
	mount = forecast_page
	heading("ПРОГНОЗ СЕРИИ", Rect2(0, 0, 293, 30), 19)
	label("Прямые   П → Л → П   ·   без пауз", Rect2(0, 31, 293, 24), 14, ASH)
	for column in 2:
		var x := 120 + 86 * column
		var title := label(["Было", "Примерка"][column], Rect2(x, 58, 84, 23), 14, ASH)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for row in 5:
			var y := 84 + 29 * row
			if column == 0:
				label(["Удары", "Время", "Заряд после", "Пик нагрева", "Запас ног"][row], Rect2(0, y, 120, 26), 15, ASH)
			var value := label("", Rect2(x, y, 84, 26), 16, PAPER)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.mouse_filter = Control.MOUSE_FILTER_STOP
			value.tooltip_text = [
				"Сколько прямых можно начать без подзарядки. Ведущая рука правая.",
				"Время выполненных ударов с возвратом в стойку.",
				"Остаток заряда после выполненных ударов.",
				"Оценка нагрева самого горячего сустава при старте с холодными приводами.",
				"Доступное усилие слабейшей ноги относительно штатного. Влияет на шаг и торможение."
			][row]
			forecast_rows.append(value)
	forecast_note = label("", Rect2(0, 233, 293, 28), 14, ORANGE)
	label("Оценка со 100% заряда, без контакта", Rect2(0, 264, 293, 25), 13, ASH)
	forecast_page.hide()
	fitting.hide()
	mount = null
	records = page()
	mount = records
	heading("СЛОТЫ", Rect2(24, 92, 245, 32), 19)
	for i in 10:
		var b := action("", Rect2(24, 133 + i * 45, 252, 41), select_record.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		record_buttons.append(b)
	record_preview = heading("", Rect2(293, 541, 470, 39), 17)
	record_title = heading("", Rect2(784, 92, 291, 41), 21, ORANGE)
	record_details = label("", Rect2(784, 143, 291, 235), 16, PAPER)
	record_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	save_button = action("Записать", Rect2(783, 393, 293, 50), store_record)
	load_button = action("Загрузить в сборку", Rect2(783, 458, 293, 50), load_record)
	remove_button = action("Удалить", Rect2(783, 523, 293, 50), delete_record)
	remove_button.add_theme_color_override("font_color", RED)
	action("К СБОРКЕ", Rect2(889, 604, 187, 48), switch_section.bind(0), true)
	label("Библиотека    /    Esc", Rect2(24, 607, 247, 42), 15, ASH)
	mount = null
	chip = action("", Rect2(24, 604, 252, 48), accept_build.bind(true))
	chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status = label("", Rect2(293, 594, 417, 78), 14, ASH)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	back = action("Отмена   Esc", Rect2(724, 604, 151, 48), go_back)
	apply_button = action("Сохранить сборку", Rect2(889, 604, 187, 48), accept_build.bind(false), true)
	add_modules(set_modules)
	add_child(presentation)
	presentation.hidden.connect(close_presentation)
	add_child(exhibit)
	exhibit.done.connect(close_exhibit)
	hide()


func open_exhibit(model_id := 2) -> void:
	if original or exhibit.visible:
		return
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	preview.hide()
	exhibit.open(pair[selected], selected == 1, model_id)


func close_exhibit(install: bool) -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	preview.show()
	if install:
		pair[selected] = exhibit.trial
		show_profile(selected)
	if visible:
		var buttons := {0: klepka_button, 1: igla_button, 2: exhibit_button, 3: phantom_button, 4: baron_button, 5: grom_button}
		buttons[exhibit.model_id].grab_focus()


func close_presentation() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if visible:
		refresh()


func toggle_stats() -> void:
	show_stats(not detail_page.visible)


func toggle_forecast() -> void:
	var active := not forecast_page.visible
	show_stats(false)
	forecast_page.visible = active
	model_page.visible = not active
	forecast_button.text = "К моделям" if active else "Прогноз"
	style_action(forecast_button, active)
	if active:
		update_forecast()


func update_forecast() -> void:
	var prior: Loadout = original if original else pair[selected]
	var before := Forecast.new(prior.kit, prior.modules).values()
	var estimate := Forecast.new(kit, pair[selected].modules)
	var after := estimate.values()
	for row in 5:
		forecast_rows[row].text = before[row]
		var item := forecast_rows[5 + row]
		item.text = after[row]
		item.add_theme_color_override("font_color", PAPER if before[row] == after[row] else ORANGE)
	forecast_note.text = "Без перегрузки" if estimate.limiting.is_empty() else "Перегрузка · " + estimate.limiting
	if estimate.borderline:
		forecast_note.text = "Третий удар на пределе заряда"
	elif estimate.count < 3:
		forecast_note.text = "Перед третьим нужна пауза"


func show_stats(active: bool) -> void:
	forecast_page.hide()
	forecast_button.text = "Прогноз"
	style_action(forecast_button, false)
	detail_page.visible = active
	model_page.visible = not active
	diagnostics.text = "К моделям" if active else "Диагностика"
	back.text = "Назад   Esc" if original else "Отмена   Esc"
	style_action(diagnostics, active)


func switch_section(index: int, rebuild := true) -> void:
	if index == 2:
		if records.visible:
			switch_section(0)
		open_presentation()
		return
	point(-1)
	preview.overview = index == 0
	preview.position = Vector2(0, 79) if index == 0 else Vector2(292, 98)
	preview.size = Vector2(1100, 510) if index == 0 else Vector2(474, 437)
	assembly.visible = index == 0
	records.visible = index == 1
	for widget in [chip, apply_button, back]:
		widget.visible = assembly.visible
	preview.mouse_filter = MOUSE_FILTER_STOP if assembly.visible else MOUSE_FILTER_IGNORE
	preview.dragging = false
	if records.visible:
		preview.zoom = 1.
		preview.yaw = -.46
	for i in 3:
		style_action(sections[i], i == index)
	show_stats(false)
	cancel_confirmation()
	if records.visible:
		select_record(selected_record)
	elif rebuild:
		preview.build(kit, selected == 1, -2)


func open_presentation() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	presentation.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	presentation.open(
		pair[selected], selected, kit.title if kit.title else DEFAULTS[selected], location_id
	)


func open_modules() -> void:
	var socket := maxi(0, Loadout.Rack.PARTS.find(part))
	module_panel.open(pair[selected], kit.title if kit.title else DEFAULTS[selected], null, socket)


func set_modules(rack: Loadout.Rack) -> void:
	pair[selected].modules = rack
	refresh()


func go_back() -> void:
	if exhibit.visible:
		exhibit.close(false)
	elif records.visible:
		switch_section(0)
	elif original:
		finish(false)
	else:
		cancelled.emit()


func release_preview() -> void:
	if not visible:
		preview.clear_room()
		if exhibit.visible:
			exhibit.close(false)
		if original:
			finish(false)


func open(profiles: Array, bots: Array, file: String, guests := [false, false], side := -1) -> void:
	owner_side = side
	if side >= 0:
		part = 0
	apply_button.text = "ПРИМЕНИТЬ" if side >= 0 or guests.has(true) else "Сохранить сборку"
	save_button.visible = side < 0
	remove_button.visible = side < 0
	for i in 2:
		tabs[i].visible = side < 0 or i == side
	temporary = guests
	path = file + ".garage"
	pair = [profiles[0].copy(), profiles[1].copy()]
	for i in 2:
		if not pair[i].kit:
			pair[i].kit = bots[i].kit.copy()
	archive = read_archive(file)
	var preferences := ConfigFile.new()
	preferences.load(file + ".menu")
	preview.zoom = 1.
	preview.yaw = -.46
	preview.smooth_view = preferences.get_value("menu", "motion", true) == true
	location_id = Preview.Room.saved_site(preferences)
	preview.location(location_id)
	if preview.room.sparks:
		preview.room.sparks.emitting = false
	show()
	selected = maxi(0, side)
	assembly.show()
	records.hide()
	refresh_library(0)
	show_profile(selected)
	switch_section(0, false)


static func read_archive(file: String) -> Array:
	var entries := []
	entries.resize(10)
	var source := Loadout.save_source(file, ".garage")
	if FileAccess.file_exists(source):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
		if raw is Array and raw.size() == 10:
			for i in 10:
				var entry := Loadout.decode(raw[i])
				if entry and entry.kit:
					entries[i] = entry
	return entries


func rename_robot(value: String) -> void:
	kit.title = value.strip_edges()
	cancel_confirmation()


func show_profile(index: int) -> void:
	if owner_side >= 0 and index != owner_side:
		return
	selected = index
	for i in 2:
		var tint := AMBER if i == 0 else RED
		style_action(tabs[i], i == index)
		tabs[i].add_theme_color_override("font_color", tint if i == index else ASH)
	callsign.placeholder_text = DEFAULTS[selected]
	callsign.text = kit.title
	pick_model(kit.models[part])
	if records.visible:
		select_record(selected_record)


func toggle_mode(change := true) -> void:
	if change:
		expanded = not expanded
	mode.text = "Режим  /  Все детали" if expanded else "Режим  /  По узлам"
	for i in slots.size():
		for widget in slots[i].values():
			widget.visible = expanded or not i in [4, 5, 8, 9]
	overview.queue_redraw()


func group(id: int) -> int:
	return id - 2 if not expanded and id in [4, 5, 8, 9] else id


func point(id: int) -> void:
	id = group(id)
	if original or hover == id:
		return
	if hover >= 0:
		mark(slots[hover], false)
	hover = id
	if id >= 0:
		mark(slots[id], true)
	preview.illuminate(id)
	preview.mouse_default_cursor_shape = CURSOR_POINTING_HAND if id >= 0 else CURSOR_DRAG
	overview.queue_redraw()


func draw_links() -> void:
	for i in slots.size():
		var button: Button = slots[i].button
		if not button.visible or not preview.bounds.has(i):
			continue
		var start := preview.position + preview.anchor(i)
		if not preview.get_rect().has_point(start):
			continue
		var left := button.position.x < 550
		var end := button.position + Vector2(button.size.x if left else 0., button.size.y / 2.)
		var elbow := Vector2(339 if left else 761, end.y)
		var color := ORANGE if hover == i else Color("#ede6d7cc")
		overview.draw_polyline([start, elbow, end], Color("#0b1017a0"), 4., true)
		overview.draw_polyline([start, elbow, end], color, 2. if hover == i else 1., true)
		overview.draw_circle(start, 6., DARK, true, -1., true)
		overview.draw_circle(start, 4. if hover == i else 3., color, true, -1., true)


func pick_slot(index: int) -> void:
	if original or not overview.is_visible_in_tree():
		return
	point(-1)
	return_slot = group(index)
	original = pair[selected]
	pair[selected] = original.copy()
	overview.hide()
	fitting.show()
	for widget in sections + tabs + [apply_button, chip]:
		widget.hide()
	inspect_part(index)


func inspect_part(index: int) -> void:
	part = index
	show_stats(false)
	refresh()
	if index in [Kit.ARM_L, Kit.ARM_R]:
		inspect_arm(0)
	else:
		preview.focus_part(index)
	options[kit.models[part]].button.grab_focus()


func inspect_arm(index: int) -> void:
	preview.focus_part(part, ["", "Arm", "Fore"][index])
	for i in angles.size():
		style_action(angles[i], index == i)


func swap_part() -> void:
	inspect_part(part + 2 if part in [2, 3, 6, 7] else part - 2)


func removed_modules() -> String:
	var names := PackedStringArray()
	for socket in original.modules.slots.size():
		var id: int = original.modules.slots[socket]
		if id != pair[selected].modules.slots[socket]:
			names.append(Loadout.Rack.NAMES[id])
	return ", ".join(names)


func finish(accept: bool) -> void:
	if not original:
		return
	var notice := removed_modules() if accept else ""
	if not accept:
		pair[selected] = original
	original = null
	fitting.hide()
	overview.show()
	for widget in sections + [apply_button, chip]:
		widget.show()
	for i in 2:
		tabs[i].visible = owner_side < 0 or i == owner_side
	show_stats(false)
	refresh()
	if notice:
		status.text = "Снято — %s. Выберите замену в модулях." % notice
	var previous := preview.camera.transform
	preview.build(kit, selected == 1, -2)
	preview.camera.transform = previous
	preview.focus_part(-1)
	if visible:
		slots[return_slot].button.grab_focus()


func cycle_finish() -> void:
	kit.finish = (kit.finish + 1) % Kit.COAT.size()
	pick_model(kit.models[part])


func pick_model(index: int) -> void:
	if original:
		pair[selected].modules = original.modules.copy()
	kit.models[part] = index
	var removed: Array = pair[selected].modules.fit(kit)
	refresh()
	if removed and not original:
		status.text = (
			"Модуль «%s» снят. У новой детали другой вес или серия. Откройте «Модули» для замены."
			% Loadout.Rack.NAMES[removed[0]]
		)
	preview.build(kit, selected == 1, -2)
	preview.illuminate(hover)


func mark(cell: Dictionary, active: bool) -> void:
	style_action(cell.button, active)
	cell.title.add_theme_color_override("font_color", ORANGE if active else PAPER)


func preview_stats(index: int) -> String:
	var candidate := kit.copy()
	candidate.models[part] = index
	var rack: Loadout.Rack = pair[selected].modules.copy()
	var removed := rack.fit(candidate)
	var result := (
		"%s   /   %s"
		% [Kit.CLASSES[candidate.weight_class(part)], Kit.SERIES[candidate.series(part)]]
	)
	if part <= Kit.CORE:
		result += (
			"\n%d МГц   ·   +%.1f%% нагрева за нокдаун" % [candidate.clock(), rack.heat_gain(0.)]
		)
	else:
		var zone := Kit.zone_for(part)
		result += (
			"\nОтказ за действие   %.4f%% при 100%% HP,   %.2f%% при 50%% HP"
			% [100. * rack.failure_risk(zone, 0.), 100. * rack.failure_risk(zone, .5)]
		)
	var socket := Loadout.Rack.PARTS.find(part)
	if socket >= 0:
		var special := rack.special(socket)
		result += (
			"\n\nПо весу   ·   %s   ·   %d МГц\n%s"
			% [Loadout.Rack.NAMES[special], Loadout.Rack.MHZ[special], Loadout.Rack.INFO[special]]
		)
	if part == Kit.HEAD:
		var signature := rack.signature()
		result += (
			"\n\nПо серии   ·   %s   ·   %d МГц\n%s"
			% [
				Loadout.Rack.NAMES[signature],
				Loadout.Rack.MHZ[signature],
				Loadout.Rack.INFO[signature]
			]
		)
	if removed:
		result += "\nБудет снят модуль «%s»" % Loadout.Rack.NAMES[removed[0]]
	return result


func refresh() -> void:
	if forecast_page.visible:
		update_forecast()
	cancel_confirmation()
	for i in slots.size():
		mark(slots[i], hover == i)
		slots[i].value.text = kit.label(i)
		slots[i].value.add_theme_color_override("font_color", SERIES_TINT[kit.series(i)])
		slots[i].button.tooltip_text = (
			"%s   /   %s" % [Kit.CLASSES[kit.weight_class(i)], Kit.SERIES[kit.series(i)]]
		)
	part_title.text = Kit.LABELS[part].to_upper()
	for i in options.size():
		var cell := options[i]
		var type: int = Kit.TYPE[part]
		cell.title.text = Kit.MODELS[type][i]
		cell.button.accessibility_name = cell.title.text
		cell.info.text = "%s кг   ·   %d HP" % [str(Kit.KG[type][i]), Kit.HP[type][i]]
		if part == Kit.HEAD:
			cell.info.text = "%d МГц  ·  %d HP" % [Kit.CLOCK[i], Kit.HP[type][i]]
		cell.button.tooltip_text = preview_stats(i)
		mark(cell, kit.models[part] == i)
	var right := part % 2
	var detail: String = [
		"%s кг" % str(kit.kg(Kit.HEAD)),
		"Рама и таз",
		"Привод %d%%" % roundi(100 * kit.speed(part)),
		"Разгон %.2f с" % (kit.duration(right, int(not pair[selected].make_chip().stance.left)) / kit.shoulder_rate(right)),
		"Привод %d%%" % roundi(100 * kit.speed(part)),
		"Опора %d%%" % roundi(100 * pow(kit.boot(right), 2))
	][Kit.TYPE[part]]
	hint.text = (
		"%s  ·  %s  ·  %s"
		% [Kit.SERIES[kit.series(part)], Kit.CLASSES[kit.weight_class(part)], detail]
	)
	var rack: Loadout.Rack = pair[selected].modules
	rates[0].text = "+%.1f%%" % rack.heat_gain(0.)
	for n in 2:
		rates[n + 1].text = (
			"%.4f / %.4f%%"
			% [
				100. * rack.failure_risk(Kit.DRIVES[n * 2], 0.),
				100. * rack.failure_risk(Kit.DRIVES[n * 2 + 1], 0.)
			]
		)
	metrics[0].text = "%.1f кг" % kit.total()
	metrics[1].text = "%d HP" % int(kit.total(true))
	var cost: int = pair[selected].make_chip().load_mhz(pair[selected].modules)
	metrics[2].text = "%d / %d МГц" % [cost, kit.clock()]
	metrics[2].add_theme_color_override("font_color", RED if cost > kit.clock() else MINT)
	metrics[3].text = "%d%%" % roundi(kit.pace() * 100)
	metrics[4].text = "%.1f / %.1f%%" % [rack.hand_cost(0), rack.hand_cost(1)]
	metrics[4].tooltip_text = "Предельный расход заряда на удар левой и правой рукой. Фактический расход зависит от движения приводов."
	metrics[4].mouse_filter = Control.MOUSE_FILTER_STOP
	metrics[5].text = "%d ед.  ·  +%d%%/с" % [kit.battery_capacity(), kit.recovery_percent()]
	metrics[6].text = "%d%% / %d%%" % [roundi(100 * kit.shoulder_load(0)), roundi(100 * kit.shoulder_load(1))]
	metrics[6].tooltip_text = "Нагрузка относительно штатной руки корпуса. Выше 100%% — замедление. Момент плеча %d Н·м." % kit.shoulder_torque()
	metrics[6].mouse_filter = Control.MOUSE_FILTER_STOP
	metrics[6].add_theme_color_override("font_color", ORANGE if maxf(kit.shoulder_load(0), kit.shoulder_load(1)) > 1. else MINT)
	var legs := Vector2(kit.leg_load(0), kit.leg_load(1))
	metrics[7].text = "%d%% / %d%%" % [roundi(100 * legs.x), roundi(100 * legs.y)]
	metrics[7].tooltip_text = "Масса сборки относительно штатной для каждой ноги. Выше 100% — медленнее шаг и торможение."
	metrics[7].mouse_filter = Control.MOUSE_FILTER_STOP
	metrics[7].add_theme_color_override("font_color", ORANGE if legs.x > 1. or legs.y > 1. else MINT)
	summary.text = "%.1f кг   /   %d HP   /   %d МГц" % [kit.total(), kit.total(true), kit.clock()]
	paint_button.visible = part == Kit.HEAD and kit.uses_riveter(Kit.HEAD)
	paint_button.text = "Маска 001   /   " + Kit.FINISHES[kit.finish]
	for angle in angles:
		angle.visible = expanded and part in [Kit.ARM_L, Kit.ARM_R]
	related.visible = part >= 2
	if part >= 2:
		related.text = "К детали   /   " + Kit.LABELS[part + 2 if part in [2, 3, 6, 7] else part - 2]
	if original:
		var old: Kit = original.kit
		delta.text = "К сборке     %+.1f кг     %+d HP     %+d МГц" % [
			kit.total() - old.total(), kit.total(true) - old.total(true), kit.clock() - old.clock()
		]
		status.text = "Поворот мышью   /   Масштаб колесом"
		var removed := removed_modules()
		if removed:
			status.text = "При применении будут сняты — " + removed
		back.text = "Назад   Esc"
	chip.text = "Чип    ·    %s    →" % pair[selected].display_chip(pair[selected].choice)
	chip.tooltip_text = "Применить сборку и открыть плату тактики"


func accept_build(open_chip: bool) -> void:
	applied.emit(pair, open_chip)


func cancel_confirmation() -> void:
	var compact := overview.is_visible_in_tree()
	status.position.y = 619 if compact else 594
	status.size.y = 55 if compact else 78
	confirm_action = ""
	if owner_side >= 0:
		status.text = "PvP   ·   Изменения действуют в этой встрече и реваншах. Библиотека доступна только для загрузки."
		return
	status.text = (
		"Это временная сборка. Чтобы оставить её себе, выберите слот и нажмите «Записать»."
		if temporary[selected]
		else "Изменения обоих углов применятся вместе. Библиотека сохраняется отдельно."
	)


func refresh_library(index: int) -> void:
	for i in archive.size():
		var title := "Свободно"
		if archive[i]:
			title = archive[i].kit.title
			if title.is_empty():
				title = "Без имени"
		record_buttons[i].text = "%02d     %s" % [i + 1, title]
	select_record(index)


func select_record(index: int) -> void:
	cancel_confirmation()
	load_button.disabled = archive[index] == null
	remove_button.disabled = load_button.disabled
	selected_record = index
	if not records.visible:
		return
	for i in record_buttons.size():
		style_action(record_buttons[i], index == i)
	var saved: Loadout = archive[index]
	var robot: Kit = saved.kit if saved else kit
	preview.build(robot, selected == 1, -2)
	record_preview.text = (
		("СЛОТ %02d    /    " % (index + 1) if saved else "ТЕКУЩАЯ СБОРКА    /    ")
		+ (robot.title if robot.title else DEFAULTS[selected])
	)
	record_title.text = "СЛОТ %02d" % (index + 1) if saved else "СВОБОДНЫЙ СЛОТ"
	var current_name: String = kit.title if kit.title else DEFAULTS[selected]
	save_button.text = "Перезаписать" if saved else "Записать"
	save_button.tooltip_text = "Сохранить «%s» в слот %02d" % [current_name, index + 1]
	if saved:
		const Move = preload("res://scripts/ShowMove.gd")
		record_details.text = (
			"%.1f кг   /   %d HP   /   %d МГц\n\nЧип    %s\nВыход    %s\nПобеда    %s"
			% [
				robot.total(),
				robot.total(true),
				robot.clock(),
				saved.display_chip(saved.choice),
				Move.NAMES[robot.greeting],
				Move.NAMES[Move.COUNT + robot.celebration]
			]
		)
	else:
		record_details.text = (
			"Выбери заполненный слот для загрузки."
			if owner_side >= 0
			else (
				"Сюда можно записать робота «%s» вместе с чипами, модулями и анимациями."
				% current_name
			)
		)
	if owner_side < 0:
		status.text = (
			"Сейчас в сборке «%s». Загрузка заменит её роботом из слота." % current_name
			if saved
			else "Запись в библиотеку сохраняется сразу."
		)


func store_record() -> void:
	if owner_side >= 0:
		return
	if archive[selected_record] and confirm_action != "save":
		confirm_action = "save"
		status.text = (
			"Заменить слот %02d роботом «%s»? Нажми «Перезаписать» ещё раз."
			% [selected_record + 1, kit.title if kit.title else DEFAULTS[selected]]
		)
		return
	update_record(pair[selected].copy(), "Сборка и чип записаны в библиотеку.")


func delete_record() -> void:
	if owner_side >= 0 or not archive[selected_record]:
		return
	if confirm_action != "delete":
		confirm_action = "delete"
		status.text = "Нажми «Удалить» ещё раз, чтобы освободить выбранный слот."
		return
	update_record(null, "Слот освобождён.")


func update_record(entry: Loadout, message: String) -> void:
	if owner_side >= 0:
		return
	var index := selected_record
	var next := archive.duplicate()
	next[index] = entry
	var payload := []
	for profile in next:
		payload.append(profile.data() if profile else null)
	var error := Loadout.write_data(payload, path)
	if error != OK:
		status.text = "Ошибка записи. " + error_string(error)
		return
	archive = next
	refresh_library(index)
	status.text = message


func load_record() -> void:
	if not archive[selected_record]:
		return
	pair[selected] = archive[selected_record].copy()
	switch_section(0, false)
	show_profile(selected)
	status.text = "Сборка загружена в выбранный угол. Подтверди изменения, чтобы применить."
