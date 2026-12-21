extends "res://scripts/GarageStyle.gd"

signal applied(pair: Array, edit_chip: bool)
signal cancelled

const Kit = preload("res://scripts/RobotKit.gd")
const Preview = preload("res://scripts/KitPreview.gd")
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
var modules: Button
var back: Button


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
	mount = assembly
	heading("ДЕТАЛИ", Rect2(25, 92, 245, 32), 19)
	for i in Kit.LABELS.size():
		var y := 133 + i * 45
		var cell := action("", Rect2(24, y, 252, 41), pick_slot.bind(i))
		cell.accessibility_name = Kit.LABELS[i]
		var title := label(Kit.LABELS[i], Rect2(36, y, 121, 41), 15, PAPER)
		var value := label("", Rect2(147, y, 116, 41), 14, ASH)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slots.append({"button": cell, "title": title, "value": value})
	callsign.max_length = 16
	callsign.add_theme_stylebox_override("normal", box(TILE, BORDER, 2))
	callsign.text_changed.connect(rename_robot)
	label("Имя", Rect2(294, 542, 50, 38), 15, ASH)
	place(callsign, Rect2(345, 541, 229, 39))
	callsign.tooltip_text = "Имя робота, до 16 символов"
	var help := label("Поворот мышью\nМасштаб колесом", Rect2(586, 539, 177, 44), 13, ASH)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	mount = assembly
	detail_page = Control.new()
	place(detail_page, Rect2(783, 92, 293, 309))
	mount = detail_page
	heading("ДИАГНОСТИКА", Rect2(0, 0, 291, 32), 19)
	for i in 3:
		var y := 39 + i * 59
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
		rates.append(label("", Rect2(0, y + 25, 293, 32), 18, PAPER))
	label("Значения при полной прочности", Rect2(0, 272, 293, 34), 14, ASH)
	mount = assembly
	for i in 5:
		var y := (388 + i * 27) if i < 3 else (221 + (i - 3) * 26)
		if i >= 3:
			mount = detail_page
		label(
			["Масса", "Прочность", "Нагрузка ЦПУ", "Темп шага", "Удар Л / П"][i],
			Rect2(784 if i < 3 else 0, y, 134, 25),
			15,
			ASH
		)
		var stat := label("", Rect2(910 if i < 3 else 127, y, 164, 25), 15)
		stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		metrics.append(stat)
	mount = assembly
	diagnostics = action("", Rect2(783, 477, 293, 43), toggle_stats)
	modules = action("Модули", Rect2(783, 530, 293, 47), open_modules)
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
	apply_button = action("СОХРАНИТЬ", Rect2(889, 604, 187, 48), accept_build.bind(false), true)
	add_modules(set_modules)
	add_child(presentation)
	presentation.hidden.connect(close_presentation)
	hide()


func close_presentation() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if visible:
		refresh()


func toggle_stats() -> void:
	show_stats(not detail_page.visible)


func show_stats(active: bool) -> void:
	detail_page.visible = active
	model_page.visible = not active
	diagnostics.text = "К выбору модели" if active else "Диагностика"
	back.text = "Назад   Esc" if active else "Отмена   Esc"
	style_action(diagnostics, active)


func switch_section(index: int, rebuild := true) -> void:
	if index == 2:
		if records.visible:
			switch_section(0)
		open_presentation()
		return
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
		preview.build(kit, selected == 1, part)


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
	if records.visible:
		switch_section(0)
	elif detail_page.visible:
		show_stats(false)
	else:
		cancelled.emit()


func release_preview() -> void:
	if not visible:
		preview.clear_room()


func open(profiles: Array, bots: Array, file: String, guests := [false, false], side := -1) -> void:
	owner_side = side
	if side >= 0:
		part = 0
	apply_button.text = "ПРИМЕНИТЬ" if side >= 0 or guests.has(true) else "СОХРАНИТЬ"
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


func pick_slot(index: int) -> void:
	part = index
	show_stats(false)
	refresh()
	preview.highlight(index)


func pick_model(index: int) -> void:
	kit.models[part] = index
	var removed: Array = pair[selected].modules.fit(kit)
	refresh()
	if removed:
		status.text = (
			"Модуль «%s» снят. У новой детали другой вес или серия. Откройте «Модули» для замены."
			% Loadout.Rack.NAMES[removed[0]]
		)
	preview.build(kit, selected == 1, part)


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
	cancel_confirmation()
	for i in slots.size():
		mark(slots[i], part == i)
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
		"Разгон %.2f с" % kit.duration(right, int(not pair[selected].make_chip().stance.left)),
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
	chip.text = "Чип    ·    %s    →" % pair[selected].display_chip(pair[selected].choice)
	chip.tooltip_text = "Применить сборку и открыть плату тактики"


func accept_build(open_chip: bool) -> void:
	applied.emit(pair, open_chip)


func cancel_confirmation() -> void:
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
