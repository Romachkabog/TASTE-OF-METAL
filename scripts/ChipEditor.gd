extends "res://scripts/ChipScreen.gd"

signal applied(pair: Array)
signal cancelled

var library_path := Loadout.FILE + ".library"
var workbench := preload("res://scripts/ChipWorkbench.gd").new()
var bench_button: Button
var series_button: Button
var series := preload("res://scripts/ComboPanel.gd").new()
var coach := preload("res://scripts/CoachPanel.gd").new()
var stances := preload("res://scripts/StancePanel.gd").new()
var stance_button: Button
var coach_tab: Button
var editor_tab: Button
var modules_tab: Button
var pack_stances: Array[Button] = []
var pack_budget: Array[Label] = []
var reserve_button: Button
var gallery: Control
var builder: Control
var gallery_tab: Button
var tactic_tab: Button
var engineer_tab: Button
var inspector: Control
var engineer: Control
var engineering := false
var routing: Array[OptionButton] = []
var state_fields: Array[LineEdit] = []
var group_switch: Button
var state_jumps: Array[Button] = []
var state_summary: Label
var route_title: Label
var apply_button: Button
var install_custom: Button
var cards: Array[Dictionary] = []
var last_bout: Array
var footer: Label
var drafts: Array
var selected := 0
var owner_side := -1
var rows: Array[Dictionary] = []
var tabs: Array[Button] = []
var presets: Array[Button] = []
var load_label: Label
var speed: Label
var usage: ProgressBar
var hint: Label
var count_label: Label
var focused := 0
var pages: Array[Button] = []
var logic: OptionButton
var extra_sensor: OptionButton
var threshold: SpinBox
var threshold2: SpinBox
var poll: OptionButton
var cooldown: SpinBox
var reserve_energy: SpinBox
var priority_input: SpinBox
var compare: Array[Button] = []
var pack_picks: Array[OptionButton] = []
var personal_tabs: Array[Button] = []
var design := 0
const Tactic = preload("res://scripts/TacticText.gd")
var sensor_pick: OptionButton
var action_pick: OptionButton
var new_card: Button
var remove_card: Button
var removing := false
var details: Control
var details_button: Button
var then_label: Label
var advice: Label
var add_condition: Button
var selected_profile: Loadout:
	get:
		return drafts[selected]
var rule_title: Label
var rule_stats: Label
var enabled_count: Label
var earlier: Button
var later: Button
var tint := ORANGE
var program: Program:
	get:
		return selected_profile.designs[design]


func open(pair: Array, results: Array = [], guests := [false, false], side := -1) -> void:
	owner_side = side
	details.hide()
	apply_button.text = "Применить" if guests.has(true) else "Сохранить"
	last_bout = results
	drafts = [pair[0].copy(), pair[1].copy()]
	for i in 2:
		tabs[i].visible = side < 0 or i == side
		tabs[i].text = "ЯНТАРЬ" if i == 0 else "РУБИН"
		if pair[i].kit and not pair[i].kit.title.is_empty():
			tabs[i].text = pair[i].kit.title.to_upper()
		if guests[i]:
			tabs[i].text = "Копия · " + tabs[i].text
		tabs[i].clip_text = true
		tabs[i].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	select_robot(maxi(0, side))
	show()


func _ready() -> void:
	prepare_style()
	heading("ЧИПЫ", Rect2(62, 12, 135, 54), 28)
	gallery_tab = button("КОМПЛЕКТ", Rect2(187, 15, 142, 48), show_page.bind(false))
	editor_tab = button("РЕДАКТОР", Rect2(337, 15, 142, 48), show_page.bind(true))
	stance_button = button("СТОЙКА", Rect2(487, 15, 129, 48), open_stance)
	modules_tab = button("МОДУЛИ", Rect2(624, 15, 133, 48), open_modules)
	for tab in [gallery_tab, editor_tab, stance_button, modules_tab]:
		tab.add_theme_font_override("font", heading_font)
	for i in 2:
		tabs.append(button("", Rect2(781 + i * 151, 17, 143, 44), select_robot.bind(i)))
	count_label = heading("", Rect2(25, 84, 640, 40), 19)
	load_label = label("", Rect2(691, 81, 226, 32), 14, ASH)
	speed = label("", Rect2(905, 81, 171, 32), 15)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	usage = ProgressBar.new()
	usage.show_percentage = false
	usage.tooltip_text = "Расчёт при полном опросе. В бою расход зависит от активных условий и пауз."
	usage.add_theme_stylebox_override("background", box(BORDER))
	place(usage, Rect2(692, 116, 383, 7))
	coach_tab = button("Тренер", Rect2(), open_coach)
	tactic_tab = button("Тактик", Rect2(), show_page.bind(true))
	engineer_tab = button("Инженер", Rect2(), show_page.bind(true, true))
	coach_tab.tooltip_text = "Выберите готовый стиль и настройте его ползунками."
	tactic_tab.tooltip_text = "Создавайте правила из условий, действий и приоритетов."
	engineer_tab.tooltip_text = "Настраивайте состояния, переходы и группы текущего чипа."
	gallery = page()
	mount = gallery
	for i in 3:
		var x := 24 + 354 * i
		heading(["СТАРТ", "ЗАПАС", "ПАМЯТЬ"][i], Rect2(x, 129, 145, 27), 15, ASH)
		var remaining := label("", Rect2(x + 99, 129, 236, 27), 14)
		remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pack_budget.append(remaining)
		var menu := OptionButton.new()
		menu.fit_to_longest_item = false
		menu.add_theme_font_size_override("font_size", 15)
		menu.get_popup().add_theme_constant_override("v_separation", 9)
		menu.get_popup().add_theme_stylebox_override("panel", box(DARK, BORDER))
		menu.item_selected.connect(equip.bind(i))
		place(menu, Rect2(x, 158, 240, 40))
		pack_picks.append(menu)
		pack_stances.append(button("Стойка", Rect2(x + 247, 158, 96, 40), open_pack_stance.bind(i)))
	for i in Program.PRESETS.size():
		add_card(i)
	builder = page()
	mount = builder
	label("Чип", Rect2(53, 152, 40, 34), 14, ASH)
	for i in 3:
		personal_tabs.append(
			button("%d" % (i + 1), Rect2(91 + i * 36, 152, 33, 34), pick_design.bind(i))
		)
	install_custom = button("На старт", Rect2(203, 152, 111, 34), install)
	new_card = button("+ Карточка", Rect2(329, 152, 159, 34), create_card)
	paint(new_card, Color("#254947"), MINT)
	remove_card = button("Убрать", Rect2(496, 152, 163, 34), clear_card)
	remove_card.tooltip_text = "Освободить место. Чтобы временно выключить правило, нажмите галочку."
	label("Стр.", Rect2(53, 194, 40, 31), 14, ASH)
	for i in Program.SIZE / Program.PAGE_SIZE:
		var first := i * Program.PAGE_SIZE
		pages.append(button(str(i + 1), Rect2(91 + i * 36, 194, 33, 31), focus_slot.bind(first)))
		pages[i].tooltip_text = "Правила %02d – %02d" % [first + 1, first + Program.PAGE_SIZE]
	enabled_count = label("", Rect2(388, 192, 136, 34), 14, MINT)
	label("ПРИОРИТЕТ", Rect2(555, 193, 100, 34), 12, ASH)
	for index in Program.SIZE:
		add_slot(index)
	inspector = subpanel()
	mount = inspector
	add_inspector()
	engineer = subpanel()
	mount = engineer
	add_engineer()
	mount = null
	hint = label("", Rect2(52, 537, 995, 46), 15, ASH)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer = label("", Rect2(25, 597, 642, 62), 15, ASH)
	button("Отмена   Esc", Rect2(724, 604, 150, 48), cancelled.emit)
	apply_button = action("Сохранить", Rect2(888, 604, 187, 48), confirm, true)
	bench_button = button("Стиль и библиотека", Rect2(458, 91, 201, 43), open_workbench)
	series_button = button("Комбинации", Rect2(311, 91, 141, 43), open_series)
	reserve_button = button("В запас", Rect2(538, 604, 174, 48), reserve_design)
	add_modules(apply_modules)
	module_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	module_panel.hidden.connect(close_modules)
	add_child(series)
	series.applied.connect(apply_draft)
	series.hidden.connect(close_series)
	add_child(workbench)
	workbench.applied.connect(apply_draft)
	workbench.hidden.connect(close_workbench)
	add_child(coach)
	coach.applied.connect(apply_coach)
	coach.hidden.connect(close_coach)
	add_child(stances)
	stances.hidden.connect(close_stance)
	stances.accepted.connect(refresh)
	hide()


func reserve_design() -> void:
	equip(Loadout.CUSTOM + design, 1)


func open_pack_stance(slot: int) -> void:
	var pack := selected_profile.pack()
	if slot < pack.size():
		open_stance(pack[slot])


func open_stance(chip_id := -1) -> void:
	reset_clear()
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	stances.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	if chip_id < 0:
		chip_id = Loadout.CUSTOM + design if builder.visible else selected_profile.choice
	stances.open(selected_profile, chip_id)


func close_stance() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	stance_button.grab_focus()


func open_coach() -> void:
	reset_clear()
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	coach.open(selected_profile, design, tabs[selected].text)


func close_coach() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	coach_tab.grab_focus()


func apply_coach(chip: Program, slot: int, equip_start: bool) -> void:
	design = slot
	selected_profile.designs[slot] = chip
	focused = 0
	for index in chip.coach.rows:
		if index >= 0:
			focused = index
			break
	if equip_start:
		selected_profile.equip(0, Loadout.CUSTOM + slot)
	show_page(not equip_start)
	if not equip_start:
		rows[focused].grip.grab_focus()
	if equip_start:
		footer.text = (
			"Чип %d готов к старту. Нажмите «%s», чтобы подтвердить комплект."
			% [slot + 1, apply_button.text]
		)
		apply_button.grab_focus()


func open_series() -> void:
	reset_clear()
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	series.open(selected_profile, design, focused)


func close_series() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	series_button.grab_focus()
	if series.applied_draft:
		hint.text = "Чтобы сохранить серии, подтвердите изменения в редакторе."


func open_workbench() -> void:
	reset_clear()
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	workbench.open(selected_profile, design, library_path, owner_side >= 0)


func close_workbench() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	bench_button.grab_focus()


func apply_draft(chip: Program) -> void:
	selected_profile.designs[design] = chip
	refresh()


func open_modules() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var preview := Loadout.CUSTOM + design if builder.visible else selected_profile.choice
	module_panel.open(selected_profile, tabs[selected].text, null, 0, preview)


func close_modules() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	modules_tab.grab_focus()


func apply_modules(rack: Loadout.Rack) -> void:
	selected_profile.modules = rack
	refresh()


func reset_clear() -> void:
	removing = false
	remove_card.text = "Убрать"


func empty_card() -> Dictionary:
	return Program.rule(Program.Sensor.NEAR, Program.Action.ADAPT, 50, false)


func create_card() -> void:
	# Leave disabled custom rules intact. Prefer empty space on the open page.
	var blank := empty_card()
	var start := focused / Program.PAGE_SIZE * Program.PAGE_SIZE
	for step in Program.SIZE:
		var i := (start + step) % Program.SIZE
		if program.slots[i] == blank:
			edit(true, i, "enabled")
			(routing[0] if engineering else sensor_pick).grab_focus()
			return
	hint.text = "Все места заняты. Выберите ненужную карточку и нажмите «Убрать»."


func clear_card() -> void:
	if program.slots[focused].enabled and program.active_count() <= Program.MIN_ACTIVE:
		hint.text = "Оставьте хотя бы одну активную карточку."
		return
	if not removing:
		removing = true
		remove_card.text = "Убрать №%02d?" % (focused + 1)
		hint.text = "Нажмите ещё раз, чтобы удалить выбранную карточку из чипа."
		return
	program.slots[focused] = empty_card()
	refresh()


func pick_design(index: int) -> void:
	design = index
	focus_slot(0)


func install() -> void:
	equip(Loadout.CUSTOM + design, 0)


func equip(index: int, slot: int) -> void:
	selected_profile.equip(slot, index)
	refresh()


func refresh_pack() -> void:
	var pack := selected_profile.pack()
	var costs: Array[int] = []
	var clock := selected_profile.cpu()
	for id in Loadout.TOTAL:
		costs.append(selected_profile.make_chip(id).load_mhz(selected_profile.modules))
	for i in pack_picks.size():
		var menu := pack_picks[i]
		menu.clear()
		menu.disabled = i >= pack.size()
		pack_stances[i].disabled = menu.disabled
		pack_budget[i].text = ""
		pack_stances[i].tooltip_text = ""
		style_action(menu)
		if menu.disabled:
			menu.add_item("Нужен модуль «Память»")
			menu.tooltip_text = "Откройте «Модули» и установите «Память» в голову."
			continue
		for id in Loadout.TOTAL:
			menu.add_item(
				(
					"%s   ·   %d МГц    /    %s"
					% [
						selected_profile.display_chip(id),
						costs[id],
						balance_text(clock - costs[id])
					]
				)
			)
		menu.select(pack[i])
		menu.text = "%s   ·   %d МГц" % [selected_profile.display_chip(pack[i]), costs[pack[i]]]
		var chosen := selected_profile.make_chip(pack[i])
		var left := clock - costs[pack[i]]
		pack_budget[i].text = balance_text(left)
		pack_budget[i].add_theme_color_override("font_color", budget_color(left))
		pack_stances[i].tooltip_text = "Изменить стойку • " + chosen.stance.describe()
		menu.tooltip_text = (
			chosen.stance.describe() + "\nВыбор уже взятого чипа поменяет чипы местами."
		)
		style_action(menu, i == 0)
	for i in cards.size():
		var pos := pack.find(i)
		cards[i].status.text = ["На старте", "Запас", "Память"][pos] if pos >= 0 else "На старт  →"
		cards[i].status.add_theme_color_override(
			"font_color", (tint if pos == 0 else MINT) if pos >= 0 else ASH
		)
		var free := clock - costs[i]
		cards[i].cost.text = balance_text(free)
		cards[i].cost.add_theme_color_override("font_color", budget_color(free))


func add_card(i: int) -> void:
	var x := 24 + (i % 3) * 354
	var y := 213 + floori(i / 3.) * 150
	var card := button("", Rect2(x, y, 343, 140), use_preset.bind(i))
	presets.append(card)
	var chip := Program.new(i)
	var summary := PackedStringArray()
	for slot in chip.slots:
		if slot.enabled:
			summary.append(
				(
					"%d   %s → %s"
					% [slot.priority, Program.describe(slot), Program.ACTIONS[slot.action]]
				)
			)
	card.tooltip_text = "%d правил   /   %s" % [chip.active_count(), "\n".join(summary)]
	card.accessibility_name = Program.PRESETS[i]
	var id_label := label("0%d" % (i + 1), Rect2(x + 16, y + 11, 36, 35), 16, MINT)
	heading(Program.PRESETS[i], Rect2(x + 52, y + 8, 273, 36), 19)
	var description := label("", Rect2(x + 16, y + 45, 314, 63), 14, ASH)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	description.text = Program.DESCRIPTIONS[i]
	var cost := label("", Rect2(x + 16, y + 106, 181, 28), 14, ASH)
	var status := label("", Rect2(x + 191, y + 105, 136, 29), 15)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cards.append({"number": id_label, "status": status, "cost": cost})


func show_page(custom: bool, advanced := false) -> void:
	engineering = custom and advanced
	engineer.visible = engineering
	inspector.visible = not engineering
	gallery.visible = not custom
	builder.visible = custom
	bench_button.visible = custom
	series_button.visible = custom
	reserve_button.visible = custom
	footer.size.x = 505 if custom else 676
	count_label.visible = not custom
	hint.visible = custom
	var modes := [coach_tab, tactic_tab, engineer_tab]
	for i in modes.size():
		var tab: Button = modes[i]
		tab.clip_text = true
		tab.text = (
			["Тренер", "Тактик", "Инженер"][i]
			if custom
			else [
				"Тренер    /    Стиль и ползунки",
				"Тактик    /    Правила и комбо",
				"Инженер    /    Состояния"
			][i]
		)
		tab.position = Vector2(24 + i * 95, 91) if custom else Vector2(24 + 354 * i, 521)
		tab.size = Vector2(90, 43) if custom else Vector2(343, 51)
		tab.add_theme_font_size_override("font_size", 15 if custom else 16)
	footer.add_theme_font_size_override("font_size", 13 if custom else 15)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refresh()


func dropdown(values: Array, rect: Rect2, field: String, index: int) -> OptionButton:
	var option := OptionButton.new()
	option.fit_to_longest_item = false
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	option.add_theme_font_size_override("font_size", 14)
	option.get_popup().add_theme_font_size_override("font_size", 15)
	option.get_popup().add_theme_constant_override("v_separation", 4)
	option.get_popup().add_theme_stylebox_override("panel", box(DARK, BORDER))
	if field == "link":
		for title in values:
			option.add_item(title)
		option.item_selected.connect(edit.bind(index, field))
	else:
		populate_choices(option, values, edit.bind(index, field))
	place(option, rect)
	return option


func add_slot(index: int) -> void:
	var y := 233 + (index % Program.PAGE_SIZE) * 50
	var grip := button("", Rect2(52, y, 607, 46), focus_slot.bind(index))
	grip.mouse_default_cursor_shape = Control.CURSOR_DRAG
	grip.set_drag_forwarding(start_drag.bind(index), can_drop, drop.bind(index))
	var order := label("⋮ %02d" % (index + 1), Rect2(61, y, 43, 46), 15)
	var condition := label("", Rect2(106, y + 1, 437, 22), 14)
	var response := label("", Rect2(106, y + 22, 437, 22), 14)
	for line in [condition, response]:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var value := label("", Rect2(547, y, 53, 46), 17)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var enabled := button("", Rect2(609, y + 6, 40, 34), Callable())
	enabled.toggle_mode = true
	enabled.toggled.connect(edit.bind(index, "enabled"))
	enabled.set_drag_forwarding(Callable(), can_drop, drop.bind(index))
	rows.append(
		{
			"grip": grip,
			"order": order,
			"enabled": enabled,
			"condition": condition,
			"response": response,
			"value": value,
			"controls": [grip, order, condition, response, value, enabled]
		}
	)


func refresh_card(i: int) -> void:
	var row := rows[i]
	var visible_page := i / Program.PAGE_SIZE == focused / Program.PAGE_SIZE
	for control in row.controls:
		control.visible = visible_page
	if not visible_page:
		return
	var slot: Dictionary = program.slots[i]
	var blank := slot == empty_card()
	var fill := Color("#422c20") if i == focused else (TILE if slot.enabled else Color("#19191c"))
	paint(row.grip, fill, MINT)
	row.grip.add_theme_stylebox_override("normal", box(fill, tint if i == focused else BORDER, 7))
	row.order.add_theme_color_override("font_color", tint if i == focused else ASH)
	row.condition.text = "Свободное место" if blank else Tactic.condition(slot)
	row.response.text = "Нажмите +, чтобы включить" if blank else Tactic.response(slot)
	if engineering and not blank:
		row.condition.text = "%s  %s" % [Tactic.condition(slot), Tactic.response(slot)]
		row.response.text = program.route(slot)
	elif slot.state or slot.next_state or slot.group:
		row.condition.text = (
			(
				"[%s → %s]  "
				% [
					str(slot.state) if slot.state else "все",
					str(slot.next_state) if slot.next_state else "="
				]
			)
			+ row.condition.text
		)
	if slot.combo:
		var plan: Dictionary = program.combos[slot.combo - 1]
		var text := (
			"◆ %s  ·  %d  ·  %s" % [plan.title, plan.moves.size(), Program.ACTIONS[slot.action]]
		)
		if engineering:
			row.condition.text = Tactic.condition(slot) + " → " + text
		else:
			row.response.text = text
	if slot.enabled and not program.available(slot):
		row.response.text = "Группа выкл.   ·   " + row.response.text
	row.condition.add_theme_color_override("font_color", TEXT if slot.enabled else ASH)
	row.response.add_theme_color_override("font_color", MINT if program.available(slot) else ASH)
	row.value.text = "" if blank else str(slot.priority)
	row.value.add_theme_color_override("font_color", tint if slot.enabled else ASH)
	row.enabled.set_pressed_no_signal(slot.enabled)
	row.enabled.text = "✓" if slot.enabled else "+"
	paint(row.enabled, Color("#244844") if slot.enabled else BORDER, MINT if slot.enabled else ASH)
	row.enabled.tooltip_text = "Отключить карточку" if slot.enabled else "Включить карточку"
	row.grip.tooltip_text = (
		"%s\n%s\nОпрос %d мс   ·   Пауза %.1f с   ·   до %s"
		% [row.condition.text, row.response.text, slot.poll_ms, slot.cooldown * .1, estimate(i)]
	)


func number(rect: Rect2, maximum: float, field: String, step := 1., low := 0.) -> SpinBox:
	var n := SpinBox.new()
	n.min_value = low
	n.max_value = maximum
	n.step = step
	n.custom_arrow_step = step
	n.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var input := n.get_line_edit()
	input.add_theme_font_size_override("font_size", 16)
	input.add_theme_stylebox_override("normal", box(DARK, BORDER))
	input.add_theme_stylebox_override("focus", box(DARK, MINT))
	input.select_all_on_focus = true
	n.update_on_text_changed = false
	# SpinBox defers validation. Commit before a click can switch rules or
	# close the editor, even when mouse down and up arrive in one frame.
	input.focus_exited.connect(n.apply)
	n.value_changed.connect(number_changed.bind(field))
	place(n, rect)
	return n


func number_changed(value: float, field: String) -> void:
	if drafts.is_empty() or not visible:
		return
	edit(roundi(value * (10. if field == "cooldown" else 1.)), -1, field)


func flip(index: int) -> void:
	var key := "above" if index == 0 else "above2"
	edit(not program.slots[focused][key], focused, key)


func subpanel() -> Control:
	var area := Control.new()
	area.mouse_filter = MOUSE_FILTER_IGNORE
	builder.add_child(area)
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return area


func add_engineer() -> void:
	for rect in [Rect2(674, 150, 373, 174), Rect2(674, 332, 373, 196)]:
		var base := Panel.new()
		base.add_theme_stylebox_override("panel", box(TILE, BORDER, 3))
		place(base, rect)
	route_title = heading("", Rect2(689, 155, 160, 32), 15, ORANGE)
	button("Условие и действие", Rect2(850, 156, 182, 32), show_page.bind(true))
	for i in 4:
		var y: int = [194, 236, 278, 340][i]
		label(
			["Работает в", "Перейти в", "Группа", "Старт раунда"][i],
			Rect2(689, y, 123, 36),
			14,
			ORANGE if i == 3 else PAPER
		)
		var pick := OptionButton.new()
		pick.fit_to_longest_item = false
		pick.add_theme_font_size_override("font_size", 14)
		pick.tooltip_text = [
			"В каком состоянии робот проверяет это правило.",
			"Новое состояние после выбора действия.",
			"Свяжите несколько правил, чтобы отключать их вместе.",
			"Начальное состояние для всех правил чипа."
		][i]
		paint(pick, DARK, MINT if i == 1 else PAPER)
		pick.item_selected.connect(route_changed.bind(i))
		place(pick, Rect2(810, y, 131 if i == 2 else 222, 36))
		routing.append(pick)
	group_switch = button("", Rect2(947, 278, 85, 36), toggle_group)
	group_switch.add_theme_font_size_override("font_size", 13)
	group_switch.tooltip_text = "Включить или отключить все правила группы на чипе."
	state_summary = label("", Rect2(689, 379, 345, 25), 13, ASH)
	for i in Program.STATES.size():
		var x := 689 + i % 2 * 175
		var y := 406 + i / 2 * 39
		var jump := button(str(i + 1), Rect2(x, y, 33, 33), jump_to_state.bind(i + 1))
		state_jumps.append(jump)
		var field := LineEdit.new()
		field.max_length = 14
		field.add_theme_font_size_override("font_size", 14)
		field.add_theme_stylebox_override("normal", box(DARK, BORDER))
		field.select_all_on_focus = true
		field.text_changed.connect(rename_state.bind(i))
		field.focus_exited.connect(refresh)
		field.text_submitted.connect(func(_value): get_viewport().gui_release_focus())
		place(field, Rect2(x + 36, y, 132, 33))
		state_fields.append(field)


func jump_to_state(id: int) -> void:
	# Follow assignments, including disabled ones, without reordering combat priority.
	for step in Program.SIZE:
		var index := (focused + step + 1) % Program.SIZE
		if program.slots[index].state == id:
			focus_slot(index)
			return
	hint.text = (
		"Нет отдельных правил для «%s». Выберите карточку и укажите это состояние в поле «Работает в»."
		% program.state_label(id)
	)


func rename_state(value: String, index: int) -> void:
	program.names[index] = (
		value.strip_edges() if not value.strip_edges().is_empty() else Program.STATES[index]
	)
	refresh()


func route_changed(index: int, field: int) -> void:
	if field == 3:
		program.start_state = index + 1
		program.current_state = index + 1
		refresh()
	else:
		edit(index, focused, ["state", "next_state", "group"][field])


func toggle_group() -> void:
	var id: int = program.slots[focused].group
	if id:
		program.muted ^= 1 << id
		refresh()


func refresh_engineer() -> void:
	var slot: Dictionary = program.slots[focused]
	route_title.text = "ПРАВИЛО   %02d" % (focused + 1)
	var titles := []
	var counts := PackedInt32Array()
	counts.resize(Program.STATES.size() + 1)
	var blank := empty_card()
	var common := 0
	for row in program.slots:
		if row != blank:
			counts[row.state] += 1
		if not row.state and program.available(row):
			common += 1
	state_summary.text = "Общие правила    /    активно %d из %d" % [common, counts[0]]
	for i in state_fields.size():
		var id := i + 1
		style_action(state_jumps[i], slot.state == id, program.start_state == id)
		state_jumps[i].tooltip_text = (
			"%s   ·   правил: %d. Нажмите для перехода к следующему."
			% [program.state_label(id), counts[id]]
		)
		state_fields[i].tooltip_text = "Переименовать состояние «%s»" % program.names[i]
		if not state_fields[i].has_focus():
			state_fields[i].text = program.names[i]
		titles.append(program.state_label(i + 1))
	var options := [["Любое состояние"] + titles, ["Без смены"] + titles, Program.GROUPS, titles]
	for i in routing.size():
		routing[i].clear()
		for title in options[i]:
			routing[i].add_item(title)
		routing[i].select([slot.state, slot.next_state, slot.group, program.start_state - 1][i])
	group_switch.disabled = not slot.group
	var off := bool(program.muted & (1 << slot.group))
	group_switch.text = "—" if not slot.group else ("Включить" if off else "Отключить")
	paint(group_switch, DARK, RED if off else MINT)
	footer.text = "Номер открывает следующее правило состояния. Названия можно менять в полях рядом."
	var scope := (
		"в любом состоянии"
		if slot.state == 0
		else "в состоянии «%s»" % program.state_label(slot.state)
	)
	var target := (
		"сохранит состояние"
		if not slot.next_state
		else "перейдёт в «%s»" % program.state_label(slot.next_state)
	)
	hint.text = (
		"Правило %02d работает %s. После выбора действия робот %s." % [focused + 1, scope, target]
	)
	if off:
		hint.text = (
			"Группа «%s» отключена. ЦПУ пропускает все её карточки." % Program.GROUPS[slot.group]
		)
	elif not slot.enabled:
		hint.text = "Карточка выключена. Нажмите + справа от её приоритета, чтобы задействовать переход."
	var missing := program.missing_state()
	if missing:
		hint.text = (
			"В состоянии «%s» нет доступных карточек. Добавьте общую карточку или измените переход."
			% program.state_label(missing)
		)


func add_inspector() -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", box(TILE, BORDER, 9))
	place(panel, Rect2(674, 150, 373, 378))
	rule_title = label("", Rect2(689, 157, 140, 32), 15, MINT)
	var route := button("Переходы", Rect2(831, 157, 110, 32), show_page.bind(true, true))
	route.tooltip_text = "Открыть это же правило в «Инженере»"
	earlier = button("↑", Rect2(950, 157, 37, 32), shift_rule.bind(-1))
	later = button("↓", Rect2(994, 157, 37, 32), shift_rule.bind(1))
	earlier.tooltip_text = "Переместить вверх"
	later.tooltip_text = "Переместить вниз"
	label("ЕСЛИ", Rect2(689, 194, 75, 35), 14, ORANGE)
	sensor_pick = dropdown(Program.SENSORS, Rect2(775, 194, 256, 35), "sensor", -1)
	logic = dropdown(["Одно", "И", "ИЛИ", "И НЕ"], Rect2(689, 268, 82, 35), "link", -1)
	logic.tooltip_text = "Добавить второе условие. Выберите «Одно», чтобы вернуться к одному."
	add_condition = button("+ Второе условие", Rect2(689, 268, 342, 35), extend_condition)
	extra_sensor = dropdown(Program.SENSORS, Rect2(775, 268, 256, 35), "secondary", -1)
	for i in 2:
		compare.append(button("<", Rect2(775, 232 + i * 74, 52, 33), flip.bind(i)))
		compare[i].tooltip_text = "Меньше или не меньше"
	threshold = number(Rect2(834, 232, 197, 33), 100, "threshold", 1., 1.)
	threshold2 = number(Rect2(834, 306, 197, 33), 100, "threshold2", 1., 1.)
	then_label = label("ТО", Rect2(689, 342, 75, 35), 14, MINT)
	action_pick = dropdown(Program.ACTIONS, Rect2(775, 342, 256, 35), "action", -1)
	label("Приоритет", Rect2(689, 386, 96, 35), 14)
	priority_input = number(Rect2(785, 386, 87, 35), 100, "priority", 1., 1.)
	priority_input.tooltip_text = "От 1 до 100. Выше число — важнее правило. При равенстве выигрывает верхняя карточка."
	details_button = button("", Rect2(880, 386, 151, 35), toggle_details)
	advice = label("", Rect2(689, 425, 344, 54), 14, ASH)
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_stats = label("", Rect2(689, 483, 342, 33), 14, MINT)
	details = Control.new()
	details.mouse_filter = MOUSE_FILTER_IGNORE
	inspector.add_child(details)
	details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mount = details
	for i in 3:
		label(["Пауза, с", "Запас ≥ %", "Опрос"][i], Rect2(689 + i * 116, 425, 111, 24), 13, ASH)
	cooldown = number(Rect2(689, 447, 108, 34), 10, "cooldown", .1)
	reserve_energy = number(Rect2(805, 447, 108, 34), 100, "energy")
	reserve_energy.tooltip_text = "Минимум стамины для выбора действия. 0 снимает ограничение."
	cooldown.tooltip_text = "Через сколько секунд карточку можно выбрать снова."
	poll = OptionButton.new()
	poll.fit_to_longest_item = false
	poll.add_theme_font_size_override("font_size", 15)
	poll.get_popup().add_theme_stylebox_override("panel", box(DARK, BORDER))
	poll.get_popup().add_theme_font_size_override("font_size", 15)
	for ms in Program.PERIODS:
		var period := str(ms * .001).replace(".", ",") + " с"
		poll.add_item(period, ms)
		poll.set_item_tooltip(poll.item_count - 1, "%d проверок в секунду" % (1000 / ms))
	poll.tooltip_text = "Как часто проверять условия. Частый опрос быстрее замечает угрозу и занимает больше МГц. Пауза действует после выбора действия."
	poll.item_selected.connect(change_period)
	place(poll, Rect2(921, 447, 110, 34))
	paint(poll, DARK, MINT)
	details.hide()


func extend_condition() -> void:
	edit(Program.Link.ALL, focused, "link")
	extra_sensor.grab_focus()


func toggle_details() -> void:
	details.visible = not details.visible
	refresh()


func estimate(index: int) -> String:
	return String.num(program.cost(index), 2).replace(".", ",") + " МГц"


func change_period(index: int) -> void:
	edit(poll.get_item_id(index), -1, "poll_ms")


func shift_rule(step: int) -> void:
	move_slot(focused, focused + step)


func focus_slot(index: int) -> void:
	focused = index
	refresh()


func refresh_inspector() -> void:
	var slot: Dictionary = program.slots[focused]
	rule_title.text = "КАРТОЧКА   %02d" % (focused + 1)
	earlier.disabled = focused == 0
	later.disabled = focused == Program.SIZE - 1
	remove_card.disabled = slot == empty_card()
	details_button.text = "Свернуть  −" if details.visible else "Тонкая настройка"
	details_button.add_theme_font_size_override("font_size", 13)
	advice.visible = not details.visible
	advice.text = "Чем выше приоритет, тем важнее действие. При равенстве решает порядок карточек."
	if not slot.enabled:
		advice.text = "Карточка выключена. Нажмите + справа от её приоритета, чтобы робот её использовал."
	elif slot.cooldown or slot.energy or slot.poll_ms != Program.DEFAULT_MS:
		advice.text = (
			"Пауза %.1f с   ·   Запас ≥ %d%%   ·   Опрос %d мс"
			% [slot.cooldown * .1, slot.energy, slot.poll_ms]
		)
	sensor_pick.select(sensor_pick.get_item_index(slot.sensor))
	action_pick.select(action_pick.get_item_index(slot.action))
	action_pick.tooltip_text = (
		"Смена действия отвяжет серию. Измените её через «Комбинации»."
		if slot.combo
		else "Действие карточки"
	)
	logic.select(slot.link)
	extra_sensor.select(extra_sensor.get_item_index(slot.secondary))
	var tip := "Оценка соперника. Оптика уточняет повреждения и отказы, тепловизор — стамину и нагрев."
	for pick in [sensor_pick, extra_sensor]:
		var id: int = slot.sensor if pick == sensor_pick else slot.secondary
		pick.tooltip_text = tip if id in Program.ESTIMATES else ""
		if id in Program.LOADS:
			pick.tooltip_text = "100% соответствует штатной нагрузке. Выше 100% привод перегружен."
		elif id == Program.Sensor.TRIPLE_READY:
			pick.tooltip_text = "Две рабочие руки, плечи и локти ниже 65%, хватает заряда на джеб, кросс и джеб. Дистанция проверяется отдельно."
		elif id == Program.Sensor.RECHARGED:
			pick.tooltip_text = "Заряд достиг порога возврата в бой для выбранного стиля."
		elif id == Program.Sensor.SAFETY_CHARGE:
			pick.tooltip_text = "До 50% включительно запас доступен только для опоры и подъёма."
		elif Program.local_meter(id):
			pick.tooltip_text = "С 40% растут потери, с 65% падает мощность. Для ноги берётся самый горячий сустав."
	for option in [sensor_pick, logic, extra_sensor, action_pick]:
		paint(option, DARK, MINT if option == action_pick else TEXT)
	extra_sensor.visible = slot.link != Program.Link.SINGLE
	logic.visible = extra_sensor.visible
	add_condition.visible = not extra_sensor.visible
	# Keep the action and optional second condition next to the relevant inputs.
	var second_y := 268 if Program.numeric(slot.sensor) else 234
	for control in [logic, extra_sensor, add_condition]:
		control.position.y = second_y
	compare[1].position.y = second_y + 38
	threshold2.position.y = second_y + 38
	for i in 2:
		var sensor: int = slot.sensor if i == 0 else slot.secondary
		var active := Program.numeric(sensor) and (i == 0 or extra_sensor.visible)
		var input := threshold if i == 0 else threshold2
		input.visible = active
		compare[i].visible = active
		compare[i].text = "≥" if (slot.above if i == 0 else slot.above2) else "<"
		input.set_block_signals(true)
		input.suffix = "см" if sensor == Program.Sensor.DISTANCE else "%"
		input.max_value = Program.threshold_max(sensor)
		input.value = slot.threshold if i == 0 else slot.threshold2
		input.set_block_signals(false)
	action_pick.position.y = second_y + (74 if threshold2.visible else 42)
	then_label.position.y = action_pick.position.y
	poll.select(poll.get_item_index(slot.poll_ms))
	cooldown.set_value_no_signal(slot.cooldown * .1)
	priority_input.set_value_no_signal(slot.priority)
	reserve_energy.set_value_no_signal(slot.energy)
	rule_stats.text = (
		"До %s   ·   %s" % [estimate(focused), "Включена" if slot.enabled else "Выключена"]
	)
	rule_stats.add_theme_color_override("font_color", MINT if slot.enabled else ASH)
	enabled_count.text = "Активно   %d / %d" % [program.active_count(), Program.SIZE]
	for i in pages.size():
		var current := i == focused / Program.PAGE_SIZE
		paint(pages[i], tint if current else DARK, DARK if current else TEXT)


func select_robot(index: int) -> void:
	if owner_side >= 0 and index != owner_side:
		return
	selected = index
	focused = 0
	design = maxi(0, drafts[index].choice - Loadout.CUSTOM)
	show_page(drafts[index].choice >= Loadout.CUSTOM)


func use_preset(index: int) -> void:
	equip(index, 0)


func edit(value: Variant, index: int, field: String) -> void:
	if index < 0:
		index = focused
	focused = index
	if field == "enabled" and not value and program.active_count() <= Program.MIN_ACTIVE:
		rows[index].enabled.set_pressed_no_signal(true)
		refresh()
		hint.text = "Оставьте хотя бы одно активное правило."
		return
	var slot: Dictionary = program.slots[index]
	if field == "sensor" or field == "secondary":
		var key := "threshold" if field == "sensor" else "threshold2"
		if value != slot[field] and Program.local_meter(value):
			var load_sensor: bool = value in Program.LOADS
			slot[key] = 101 if load_sensor else (51 if value == Program.Sensor.SAFETY_CHARGE else 65)
			slot["above" if field == "sensor" else "above2"] = value != Program.Sensor.SAFETY_CHARGE
		elif Program.HISTORY.has(value) and not Program.HISTORY.has(slot[field]):
			slot[key] = 60 if value in [Program.Sensor.HIST_HIGH, Program.Sensor.HIST_LOW] else 30
			slot["above" if field == "sensor" else "above2"] = true
		elif value == Program.Sensor.DISTANCE and slot[field] != value:
			slot[key] = 110
		elif Program.threshold_max(slot[field]) > 100 and slot[field] != value:
			slot[key] = 40
	if field == "action" and slot.combo and value != slot.action:
		program.assign_combo(index, 0)
	slot[field] = value if field in ["enabled", "above", "above2"] else int(value)
	refresh()


func start_drag(_pos: Vector2, index: int) -> Variant:
	var slot: Dictionary = program.slots[index]
	var preview := Button.new()
	preview.text = (
		"  %02d    %s   →   %s  "
		% [index + 1, Program.describe(slot), Program.ACTIONS[slot.action]]
	)
	paint(preview, tint, DARK)
	preview.custom_minimum_size.y = 42
	set_drag_preview(preview)
	return {"chip": index}


func can_drop(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("chip") is int and data.chip in range(Program.SIZE)


func drop(_pos: Vector2, data: Variant, index: int) -> void:
	move_slot(data.chip, index)


func move_slot(from: int, to: int) -> void:
	if from == to or to < 0 or to >= Program.SIZE:
		return
	program.move_rule(from, to)
	focus_slot(to)


func refresh_presets() -> void:
	footer.text = (
		"Выберите карточку и задайте ответ справа."
		if builder.visible
		else "Карточка ставит чип на старт. Для своей схемы выберите Тренера, Тактика или Инженера."
	)
	var viewed: Program = program if builder.visible else drafts[selected].make_chip()
	var totals := []
	totals.resize(Program.SIZE)
	totals.fill(0)
	var used := false
	for pair in last_bout:
		var ai = pair[selected]
		if ai.program.data() == viewed.data():
			used = true
			for i in Program.SIZE:
				totals[i] += ai.activations[i]
	if used:
		footer.text = "Выбор слотов за бой" + ("\n" if builder.visible else "  ")
		var start := (focused / Program.PAGE_SIZE) * Program.PAGE_SIZE if builder.visible else 0
		for i in range(start, start + Program.PAGE_SIZE):
			footer.text += "  %02d×%d" % [i + 1, totals[i]]


func refresh() -> void:
	reset_clear()
	tint = ORANGE if selected == 0 else RED
	for i in 2:
		style_action(tabs[i], i == selected)
		tabs[i].add_theme_color_override(
			"font_color", (AMBER if i == 0 else RED) if i == selected else ASH
		)
		tabs[i].tooltip_text = tabs[i].text
	var choice := selected_profile.choice
	count_label.text = "НА СТАРТЕ    /    " + selected_profile.display_chip(choice).to_upper()
	style_action(gallery_tab, gallery.visible)
	style_action(editor_tab, builder.visible)
	style_action(tactic_tab, builder.visible and not engineering)
	style_action(engineer_tab, engineering)
	for i in presets.size():
		style_action(presets[i], i == choice)
		cards[i].number.add_theme_color_override("font_color", tint)
	var custom_id := Loadout.CUSTOM + design
	var in_reserve: bool = selected_profile.pack()[1] == custom_id
	reserve_button.text = "В запасе" if in_reserve else "В запас"
	reserve_button.disabled = in_reserve
	reserve_button.tooltip_text = (
		"Поставить личный чип %d в запас. Уже взятые чипы меняются местами." % (design + 1)
	)
	install_custom.text = "На старте" if choice == custom_id else "На старт"
	style_action(install_custom, choice == custom_id, choice != custom_id)
	for i in personal_tabs.size():
		style_action(personal_tabs[i], design == i)
		personal_tabs[i].tooltip_text = selected_profile.display_chip(Loadout.CUSTOM + i)
	refresh_presets()
	var view := program if builder.visible else selected_profile.make_chip()
	stance_button.tooltip_text = view.stance.describe()
	count_label.tooltip_text = count_label.text
	var rack := selected_profile.modules
	var load_value := view.load_mhz(rack)
	var clock := selected_profile.cpu()
	usage.max_value = clock
	var extra := roundi(view.delay(clock, rack) * 1000)
	var color := RED if extra else MINT
	load_label.text = "ЦПУ   %d / %d МГц" % [load_value, clock]
	load_label.tooltip_text = (
		"Чип %d МГц  +  модули %d МГц" % [load_value - rack.cost(), rack.cost()]
	)
	speed.text = balance_text(clock - load_value)
	if extra:
		load_label.text += "   +%d мс" % extra
	speed.tooltip_text = load_label.tooltip_text
	speed.add_theme_color_override("font_color", color)
	usage.value = load_value
	usage.add_theme_stylebox_override("fill", box(color))
	if gallery.visible:
		refresh_pack()
		stance_button.tooltip_text = "Стойка на старте • " + view.stance.describe()
		return
	refresh_inspector()
	series_button.text = "◆ Комбинации" if program.slots[focused].combo else "Комбинации"
	for i in rows.size():
		refresh_card(i)
	if engineering:
		refresh_engineer()
		return
	hint.text = "Перетащите карточку за текст. При равном приоритете робот сначала проверит верхнюю."
	var slot: Dictionary = program.slots[focused]
	if slot.sensor in [Program.Sensor.LANDED, Program.Sensor.MISSED, Program.Sensor.BLOCKED]:
		hint.text = "Робот помнит результат последнего удара 2,5 с или до начала следующей атаки."
	match slot.action:
		Program.Action.DASH:
			hint.text = "Рывок с 1,38–2,08 м. Скорость, расход и пауза зависят от ног и массы сборки."
		Program.Action.BOUNCE, Program.Action.CUT:
			hint.text = "Нужны опора, свободное место и обе ноги. Все три рывка и прыжки используют общую паузу."
		Program.Action.CHECK_HOOK:
			hint.text = "Короткий боковой с 0,80–1,02 м. После удара робот смещается вбок, если есть место. Нужны обе ноги."
		Program.Action.LARIAT:
			hint.text = "Размашистый удар предплечьем на высоте шеи с 0,82–1,09 м. Противник может уйти под руку."
		Program.Action.SUPERMAN, Program.Action.KNEE, Program.Action.FLYING_KICK:
			var gap: Vector2 = Program.REACH[slot.action]
			var jump_cost := B.LEAP_COST * (1. - .12 * rack.slots.count(Loadout.Rack.COIL))
			hint.text = (
				"Прыжок с %.2f–%.2f м. Расход %.1f стамины. В воздухе нельзя сменить курс."
				% [gap.x, gap.y, jump_cost]
			)
		Program.Action.LOW_KICK:
			hint.text = "Боковой удар по опоре с 0,95–1,22 м. На замахе правая нога открыта."
		Program.Action.KICK:
			var cost := B.KICK_COST * (1. - .12 * rack.slots.count(Loadout.Rack.PIVOT))
			hint.text = (
				"Нужны обе ноги и дистанция 0,94–1,16 м. Запас стамины от %.1f, расход %.1f. Сильный удар сбивает с ног."
				% [cost + B.OVERHEAT, cost]
			)
		Program.Action.RUSH, Program.Action.RAM:
			hint.text = "Для сближения нужно 1,42–2,62 м и ещё 8 стамины. Добавьте второй удар на ближней дистанции."
		Program.Action.HEADBUTT:
			hint.text = "Удар вблизи расходует 23 стамины и изнашивает шлем. При прочности головы ниже 38% он недоступен."
		Program.Action.RETREAT:
			hint.text = "Длинный прямой с шагом назад. У канатов робот выберет другое доступное действие."
		Program.Action.COUNTER:
			hint.text = "Ответ доступен при возврате соперника в стойку. Добавьте обычную атаку с меньшим приоритетом."
	if not slot.enabled:
		hint.text = "Эта карточка выключена. Нажмите + на самой карточке, чтобы включить её."
	elif custom_id not in selected_profile.pack():
		hint.text = "Чтобы взять этот чип в бой, нажмите «На старт» или «В запас»."
	if extra > 0:
		hint.text = "Риск перегрузки ЦПУ. Увеличьте интервал опроса у менее важных правил. Проверьте очередь в тренировке."
	if (
		slot.enabled
		and slot.link == Program.Link.UNLESS
		and (
			slot.secondary == Program.Sensor.ALWAYS
			or (
				slot.secondary == slot.sensor
				and (
					not Program.numeric(slot.sensor)
					or (slot.threshold2 == slot.threshold and slot.above == slot.above2)
				)
			)
		)
	):
		hint.text = "Это правило не сработает. Второе условие исключает первое."
	elif (
		slot.enabled
		and slot.action == Program.Action.KICK
		and slot.sensor == Program.Sensor.INSIDE
		and slot.link != Program.Link.ANY
	):
		hint.text = "Вплотную нет места для удара ногой. Выберите условие «В зоне удара»."
	elif (
		slot.enabled
		and slot.action in Program.RUNS
		and slot.sensor in [Program.Sensor.NEAR, Program.Sensor.INSIDE]
		and slot.link != Program.Link.ANY
	):
		hint.text = "Слишком близко для сближения. Выберите условие «Враг далеко»."
	elif (
		slot.enabled
		and slot.action in Program.ATTACKS
		and slot.action not in Program.RUNS
		and slot.action not in Program.LEGS
		and slot.action not in Program.JUMPS
		and slot.sensor == Program.Sensor.FAR
		and slot.link != Program.Link.ANY
	):
		hint.text = "Слишком далеко для этого удара. Выберите удар с подшагом или условие «В зоне удара»."
	if (
		Program.HISTORY.has(slot.sensor)
		or (slot.link != Program.Link.SINGLE and Program.HISTORY.has(slot.secondary))
	):
		hint.text = "Верх и низ — доля за 8 ударов (минимум 3). Блок и движение — доля времени за 6 с (минимум 2 с)."
	if not has_strike():
		hint.text = "Нет активных ударов. Робот сможет двигаться и защищаться, но сам не атакует."


func has_strike() -> bool:
	for slot in program.slots:
		if (
			slot.enabled
			and (
				slot.sensor != Program.Sensor.FAR
				or slot.link == Program.Link.ANY
				or slot.action in Program.RUNS
				or slot.action == Program.Action.KICK
			)
			and slot.action in Program.ATTACKS
		):
			return true
	return false


func show_save_error(error: Error) -> void:
	var message := hint if builder.visible else footer
	message.text = "Не удалось записать схемы. " + error_string(error)


func confirm() -> void:
	for side in drafts.size():
		if owner_side >= 0 and side != owner_side:
			continue
		for id in drafts[side].pack():
			if id < Loadout.CUSTOM:
				continue
			var chip: Program = drafts[side].designs[id - Loadout.CUSTOM]
			if chip.missing_state():
				select_robot(side)
				pick_design(id - Loadout.CUSTOM)
				show_page(true, true)
				return
	applied.emit(drafts)
