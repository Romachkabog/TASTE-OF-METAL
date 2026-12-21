extends "res://scripts/ChipScreen.gd"

signal applied(chip: Program)
const Preview = preload("res://scripts/ComboPreview.gd")
const A = Program.Action
const EXAMPLES := [
	[A.JAB, A.CROSS, A.BOUNCE],
	[A.COVER_HIGH, A.RIBS, A.HOOK],
	[A.DASH, A.BODY, A.LOW_KICK],
	[A.JAB, A.CROSS, A.CHECK_HOOK]
]

var draft: Program
var profile: Loadout
var card := 0
var pick := 0
var plan: Dictionary
var row_buttons: Array[Button] = []
var steps: Array[Dictionary] = []
var title: LineEdit
var caption: Label
var forecast: Label
var summary: Label
var status: Label
var notice: Label
var host: SubViewportContainer
var sim: Preview
var guard: Button
var defending := false
var highlighted := -1
var play: Button
var block: Button
var miss: Button
var reserve: SpinBox
var add_step: Button
var remove: Button
var detach: Button
var confirming := false
var applied_draft := false


func _draw() -> void:
	super()
	for x in [265, 667]:
		draw_line(Vector2(x, 108), Vector2(x, 564), BORDER)
	draw_style_box(box(TILE, BORDER, 8), Rect2(683, 106, 362, 202))


func _ready() -> void:
	prepare_style()
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	heading("КОМБИНАЦИИ", Rect2(62, 15, 270, 48), 24, ORANGE)
	caption = label("", Rect2(316, 16, 382, 45), 16, ASH)
	forecast = label("", Rect2(700, 16, 345, 45), 16)
	forecast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("СЕРИИ ЧИПА", Rect2(53, 99, 196, 32), 14, ASH)
	for i in Program.MAX_COMBOS:
		var btn := button("", Rect2(53, 136 + i * 36, 196, 32), select_plan.bind(i))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 14)
		row_buttons.append(btn)
	title = LineEdit.new()
	title.max_length = 20
	title.placeholder_text = "Название серии"
	title.text_changed.connect(rename_plan)
	title.add_theme_font_size_override("font_size", 16)
	place(title, Rect2(282, 105, 237, 36))
	var examples := MenuButton.new()
	examples.text = "Примеры  ▾"
	paint(examples, TILE, TEXT)
	for name in ["Двойка и отскок", "Из защиты", "Сближение", "Чек-хук"]:
		examples.get_popup().add_item(name)
	examples.get_popup().index_pressed.connect(example)
	place(examples, Rect2(526, 105, 125, 36))
	for i in Program.MAX_STEPS:
		var y := 152 + i * 37
		var number := label("%02d" % (i + 1), Rect2(282, y, 28, 33), 14, ASH)
		var action := OptionButton.new()
		action.fit_to_longest_item = false
		action.add_theme_font_size_override("font_size", 14)
		for move in Program.ACTIONS:
			action.add_item(move)
		action.item_selected.connect(change_move.bind(i))
		place(action, Rect2(311, y, 223, 33))
		var up := button("↑", Rect2(539, y, 34, 33), shift.bind(i, -1))
		var down := button("↓", Rect2(578, y, 34, 33), shift.bind(i, 1))
		var erase := button("×", Rect2(617, y, 34, 33), erase_move.bind(i))
		steps.append(
			{
				"nodes": [number, action, up, down, erase],
				"action": action,
				"up": up,
				"down": down,
				"erase": erase
			}
		)
	add_step = button("+ Действие", Rect2(282, 529, 190, 36), append_move)
	paint(add_step, Color("#254947"), MINT)
	remove = button("Удалить серию", Rect2(481, 529, 170, 36), delete_plan)
	status = label("", Rect2(696, 130, 336, 150), 16, ASH)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host = SubViewportContainer.new()
	host.stretch = true
	host.mouse_filter = MOUSE_FILTER_IGNORE
	place(host, Rect2(685, 108, 358, 198))
	play = button("▶  Предпросмотр", Rect2(683, 316, 185, 36), preview)
	guard = button("", Rect2(875, 316, 170, 36), toggle_guard)
	summary = label("", Rect2(684, 354, 360, 45), 14, MINT)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("ПРЕРВАТЬ СЕРИЮ", Rect2(684, 401, 360, 28), 14, ORANGE)
	block = button("", Rect2(683, 433, 177, 36), toggle.bind("block"))
	miss = button("", Rect2(868, 433, 177, 36), toggle.bind("miss"))
	label("Стамина ниже, %", Rect2(685, 476, 223, 35), 15)
	reserve = SpinBox.new()
	reserve.max_value = 100
	reserve.get_line_edit().focus_exited.connect(reserve.apply)
	reserve.value_changed.connect(change_reserve)
	place(reserve, Rect2(920, 476, 125, 35))
	notice = label("", Rect2(685, 514, 361, 61), 14, ASH)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button("Отмена  [Esc]", Rect2(53, 600, 154, 44), hide)
	detach = button("Отвязать", Rect2(215, 600, 138, 44), unlink)
	detach.tooltip_text = "Оставить на карточке только первый приём."
	button("Сохранить серии", Rect2(556, 600, 198, 44), accept.bind(false))
	paint(
		button("Назначить на карточку", Rect2(764, 600, 281, 44), accept.bind(true)), ORANGE, DARK
	)
	hidden.connect(stop_preview)
	hide()


func open(source: Loadout, design: int, index: int) -> void:
	applied_draft = false
	profile = source
	draft = source.designs[design].copy()
	card = index
	caption.text = (
		"Чип %d    /    Карточка %02d    ·    %s"
		% [design + 1, index + 1, Program.describe(draft.slots[index])]
	)
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	defending = false
	var current: int = draft.slots[card].combo - 1
	if current < 0:
		current = draft.combos.find({})
	select_plan(maxi(0, current))
	show()
	row_buttons[pick].grab_focus()


func select_plan(i: int) -> void:
	pick = i
	plan = draft.combos[i].duplicate(true)
	if plan.is_empty():
		var first: int = draft.slots[card].action
		plan = Program.sequence(
			"Серия %02d" % (i + 1), [first, A.CROSS if first != A.CROSS else A.JAB]
		)
	title.text = plan.title
	refresh()


func edit() -> void:
	draft.put_combo(pick + 1, plan)
	refresh()


func rename_plan(value: String) -> void:
	plan.title = (
		value.strip_edges() if not value.strip_edges().is_empty() else "Серия %02d" % (pick + 1)
	)
	edit()


func example(i: int) -> void:
	if draft.combos[pick].is_empty():
		plan.title = ["Двойка и отскок", "Из защиты", "Сближение", "Чек-хук"][i]
		title.text = plan.title
	plan.moves = EXAMPLES[i].duplicate()
	edit()


func change_move(value: int, i: int) -> void:
	plan.moves[i] = value
	edit()


func shift(i: int, delta: int) -> void:
	var action: int = plan.moves.pop_at(i)
	plan.moves.insert(i + delta, action)
	edit()


func erase_move(i: int) -> void:
	if plan.moves.size() > 2:
		plan.moves.remove_at(i)
		edit()


func append_move() -> void:
	if plan.moves.size() < Program.MAX_STEPS:
		plan.moves.append(A.HOOK)
		edit()


func toggle(key: String) -> void:
	plan[key] = not plan[key]
	edit()


func change_reserve(value: float) -> void:
	plan.reserve = int(value)
	edit()


func delete_plan() -> void:
	if not confirming:
		confirming = true
		remove.text = "Удалить?"
		notice.text = "Ещё одно нажатие отвяжет эту серию от всех карточек. Первые приёмы останутся."
		return
	draft.put_combo(pick + 1, {})
	select_plan(pick)


func unlink() -> void:
	draft.assign_combo(card, 0)
	refresh()


func accept(bind_card: bool) -> void:
	if bind_card:
		draft.put_combo(pick + 1, plan)
		draft.assign_combo(card, pick + 1)
	applied_draft = true
	applied.emit(draft)
	hide()


func toggle_guard() -> void:
	defending = not defending
	refresh()


func refresh() -> void:
	stop_preview()
	var projected := draft.copy()
	projected.put_combo(pick + 1, plan)
	projected.assign_combo(card, pick + 1)
	var left := profile.cpu() - projected.load_mhz(profile.modules)
	forecast.text = "После назначения   ·   " + balance_text(left)
	forecast.add_theme_color_override("font_color", budget_color(left))
	confirming = false
	remove.text = "Удалить серию"
	remove.disabled = draft.combos[pick].is_empty()
	detach.disabled = not draft.slots[card].combo
	for i in row_buttons.size():
		var item := draft.combos[i]
		var marker := "◆" if draft.slots[card].combo == i + 1 else "%02d" % (i + 1)
		var btn := row_buttons[i]
		btn.add_theme_color_override("font_focus_color", DARK if pick == i else TEXT)
		btn.text = "%s   %s" % [marker, "Свободно" if item.is_empty() else item.title]
		btn.tooltip_text = btn.text
		paint(
			btn,
			ORANGE if pick == i else TILE,
			DARK if pick == i else (ASH if item.is_empty() else TEXT)
		)
	for i in steps.size():
		var row := steps[i]
		for node in row.nodes:
			node.visible = i < plan.moves.size()
		if i >= plan.moves.size():
			continue
		row.action.select(plan.moves[i])
		row.up.disabled = i == 0
		row.down.disabled = i + 1 == plan.moves.size()
		row.erase.disabled = plan.moves.size() <= 2
		paint(row.action, DARK, TEXT)
	add_step.disabled = plan.moves.size() == Program.MAX_STEPS
	reserve.set_value_no_signal(plan.reserve)
	for key in ["block", "miss"]:
		var btn := block if key == "block" else miss
		btn.text = ("✓  " if plan[key] else "—  ") + ("Удар в блок" if key == "block" else "Промах")
		paint(btn, Color("#254947") if plan[key] else TILE, MINT if plan[key] else ASH)
	guard.text = "Цель в блоке" if defending else "Цель открыта"
	status.text = "Проверьте серию на спарринг-партнёре.\nУсловие карточки в показе пропускается."
	var links := draft.slots.filter(func(row): return row.combo == pick + 1).size()
	summary.text = "%d из 10 действий   ·   Привязок к серии — %d" % [plan.moves.size(), links]
	notice.text = "Отказ привода, падение и недоступный приём всегда прерывают серию."
	if links > 1 or (links > 0 and draft.slots[card].combo != pick + 1):
		notice.text = "Правки этой серии затронут все связанные карточки."
	if plan.moves[0] in [A.COUNTER, A.SLIP]:
		status.text = "Для проверки реакции партнёр начнёт с прямого удара в голову."
	if not draft.slots[card].enabled:
		notice.text = "Карточка выключена. Включите её на плате после назначения."


func preview() -> void:
	stop_preview()
	highlighted = -1
	sim = Preview.new()
	sim.own_world_3d = true
	host.add_child(sim)
	sim.build(profile, draft, plan, defending)
	play.text = "↻  Повторить"
	set_process(true)


func stop_preview() -> void:
	set_process(false)
	if sim:
		host.remove_child(sim)
		sim.queue_free()
		sim = null
	play.text = "▶  Предпросмотр"


func _process(_dt: float) -> void:
	if not sim:
		return
	summary.text = sim.status
	if sim.brain and highlighted != sim.brain.combo.step:
		highlighted = sim.brain.combo.step
		for i in plan.moves.size():
			paint(
				steps[i].action,
				Color("#254947") if i == sim.brain.combo.step else DARK,
				MINT if i == sim.brain.combo.step else TEXT
			)
	if sim.done:
		set_process(false)
