extends "res://scripts/ChipScreen.gd"

const Stance = Program.Stance
const Preview = preload("res://scripts/ComboPreview.gd")
signal accepted
var profile: Loadout
var chip_id := 0
var draft: Stance
var choices: Array[Button] = []
var sliders: Array[HSlider] = []
var values: Array[Label] = []
var caption: Label
var notes: Label
var lead: OptionButton
var swap: Label
var limit: HSlider
var move: OptionButton
var hand: OptionButton
var host: SubViewportContainer
var sim: Preview
var angle := .72
var block: Button
var gait: OptionButton
var trick: OptionButton


func _draw() -> void:
	super()
	draw_style_box(box(TILE, BORDER, 9), Rect2(51, 105, 391, 458))
	draw_line(Vector2(471, 262), Vector2(1045, 262), BORDER)
	draw_line(Vector2(471, 462), Vector2(1045, 462), BORDER)


func dropdown(items: Array, rect: Rect2, callback: Callable, alphabetical := false) -> OptionButton:
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	field.add_theme_font_size_override("font_size", 15)
	if alphabetical:
		populate_choices(field, items, callback)
	else:
		for item in items:
			field.add_item(item)
		field.item_selected.connect(callback)
	place(field, rect)
	return field


func slider(rect: Rect2, low: int, high: int, step: int, callback: Callable) -> HSlider:
	var field := HSlider.new()
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value_changed.connect(callback)
	place(field, rect)
	return field


func _ready() -> void:
	prepare_style()
	mouse_filter = MOUSE_FILTER_STOP
	heading("БОЕВАЯ СТОЙКА", Rect2(62, 16, 300, 45), 23)
	caption = label("", Rect2(360, 16, 683, 45), 18, MINT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	host = SubViewportContainer.new()
	host.stretch = true
	host.mouse_default_cursor_shape = CURSOR_DRAG
	host.gui_input.connect(rotate_view)
	place(host, Rect2(56, 110, 381, 394))
	button("↶", Rect2(63, 513, 50, 38), turn.bind(-.58))
	button("↷", Rect2(121, 513, 50, 38), turn.bind(.58))
	block = button("", Rect2(180, 513, 250, 38), cover)
	for i in 4:
		var b := button(
			Stance.NAMES[i],
			Rect2(470 + (i % 2) * 292, 106 + floori(i / 2.) * 45, 283, 38),
			choose.bind(i)
		)
		choices.append(b)
	notes = label("", Rect2(471, 194, 572, 61), 15, ASH)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("Ведущая рука", Rect2(471, 271, 180, 35), 16)
	lead = dropdown(["Правая", "Левая"], Rect2(657, 271, 131, 35), change_lead)
	button("Сбросить позу", Rect2(855, 271, 189, 35), reset_pose)
	for i in 4:
		var y := 313 + i * 36
		label(Stance.LABELS[i], Rect2(471, y, 209, 34), 15)
		sliders.append(slider(Rect2(692, y + 6, 296, 22), -5, 5, 1, adjust.bind(i)))
		values.append(label("", Rect2(1002, y, 44, 34), 16, MINT))
	label("Смена при износе", Rect2(471, 470, 208, 34), 15)
	limit = slider(Rect2(692, 477, 232, 22), 0, 60, 5, threshold)
	swap = label("", Rect2(927, 470, 117, 34), 15, ORANGE)
	swap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	swap.tooltip_text = "Перехват при низкой прочности ведущей руки. При отказе или отрыве смена обязательна."
	limit.tooltip_text = swap.tooltip_text
	label("Рука для приёма", Rect2(471, 517, 173, 39), 15)
	var moves := []
	for id in Program.HAND_MOVES:
		moves.append(Program.ACTIONS[id])
	move = dropdown(moves, Rect2(633, 517, 236, 39), show_hand, true)
	hand = dropdown(Stance.HANDS, Rect2(877, 517, 167, 39), set_hand)
	hand.tooltip_text = "Настройка действует на все карточки и серии этого чипа. Если привод не работает, ударит другая рука."
	label("Движение", Rect2(53, 586, 120, 34), 15)
	gait = dropdown(Stance.GAITS, Rect2(167, 586, 251, 34), func(i): draft.gait = i)
	gait.tooltip_text = "Прессинг сокращает дистанцию. Обход добавляет боковые шаги. На отходе робот чаще разрывает дистанцию."
	label("Обман", Rect2(53, 623, 108, 34), 15)
	trick = dropdown(Stance.TRICKS, Rect2(167, 623, 251, 34), func(i): draft.trick = i)
	trick.tooltip_text = "Перед одиночным ударом робот может показать замах. Провокация добавляет отход. Расходует время и стамину."
	label("Джеб — ведущей рукой.\nКросс — задней.", Rect2(438, 590, 199, 62), 14, ASH)
	button("Отмена  [Esc]", Rect2(641, 600, 173, 43), hide)
	paint(button("Применить", Rect2(825, 600, 220, 43), accept), ORANGE, DARK)
	hidden.connect(stop)
	hide()


func open(source: Loadout, index: int) -> void:
	profile = source
	chip_id = index
	draft = profile.make_chip(chip_id).stance
	var left := profile.cpu() - profile.make_chip(chip_id).load_mhz(profile.modules)
	caption.text = profile.display_chip(chip_id) + "   /   " + balance_text(left)
	caption.add_theme_color_override("font_color", budget_color(left))
	angle = -.72 if draft.left else .72
	move.select(move.get_item_index(0))
	show_hand(0)
	show()
	sim = Preview.new()
	sim.own_world_3d = true
	host.add_child(sim)
	sim.build_stage()
	sim.boxer = Preview.Rig.new()
	sim.boxer.dueling = true
	sim.boxer.sparring = true
	sim.add_child(sim.boxer)
	rebuild()
	refresh()


func rebuild() -> void:
	sim.boxer.reset(false, {}, profile.kit, draft)
	sim.boxer.modules = profile.modules.copy()
	block.text = "Показать высокий блок"
	turn(0.)


func cover() -> void:
	if not sim.boxer.guarding:
		sim.boxer.guarding = true
		sim.boxer.high_guard = true
		block.text = "Показать низкий блок"
	elif sim.boxer.high_guard:
		sim.boxer.high_guard = false
		block.text = "Вернуться в стойку"
	else:
		release_block()


func release_block() -> void:
	sim.boxer.guarding = false
	block.text = "Показать высокий блок"


func turn(delta: float) -> void:
	angle += delta
	sim.camera.position = Vector3(3.96 * cos(angle), 1.32, 3.96 * sin(angle))
	sim.camera.look_at(Vector3(0, .98, 0))


func rotate_view(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and sim:
		turn(event.relative.x * .012)


func refresh() -> void:
	for i in 4:
		paint(choices[i], MINT if i == draft.kind else TILE, DARK if i == draft.kind else TEXT)
		sliders[i].set_value_no_signal(draft.trim[i])
		values[i].text = "%+d" % draft.trim[i] if draft.trim[i] else "0"
	notes.text = Stance.NOTES[draft.kind]
	gait.select(draft.gait)
	trick.select(draft.trick)
	lead.select(int(draft.left))
	limit.set_value_no_signal(draft.switch_at)
	swap.text = "HP ≤ %d%%" % draft.switch_at if draft.switch_at else "Только отказ"
	sim.boxer.boxing = draft.copy()


func choose(index: int) -> void:
	draft.kind = index
	if sim.boxer.guarding:
		release_block()
	refresh()


func reset_pose() -> void:
	draft.trim.fill(0)
	choose(draft.kind)


func change_lead(index: int) -> void:
	draft.left = index == 1
	rebuild()
	refresh()


func adjust(value: float, index: int) -> void:
	draft.trim[index] = int(value)
	if sim.boxer.guarding:
		release_block()
	refresh()


func threshold(value: float) -> void:
	draft.switch_at = int(value)
	refresh()


func show_hand(index: int) -> void:
	hand.select(draft.hands.get(str(Program.HAND_MOVES[index]), 0))


func set_hand(index: int) -> void:
	var key := str(Program.HAND_MOVES[move.get_selected_id()])
	if index:
		draft.hands[key] = index
	else:
		draft.hands.erase(key)


func accept() -> void:
	if chip_id >= Loadout.CUSTOM:
		profile.designs[chip_id - Loadout.CUSTOM].stance = draft.copy()
	else:
		profile.preset_stances[chip_id] = draft.copy()
	hide()
	accepted.emit()


func stop() -> void:
	if sim:
		host.remove_child(sim)
		sim.queue_free()
		sim = null
	profile = null
