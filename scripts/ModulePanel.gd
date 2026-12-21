extends "res://scripts/ChipScreen.gd"

const Rack = preload("res://scripts/ModuleRack.gd")
const Badge = preload("res://scripts/GearBadge.gd")
signal applied(rack: Rack)
var profile: Loadout
var initial: Rack
var draft: Rack
var health: Dictionary
var pick := 0
var chip_id := 0
var limited := false
var sockets: Array = []
var catalogue: Array = []
var title: Label
var selected_label: Label
var summary: Label
var tip: Label
var count: Label
var clock: Label
var locked_memory := false
var remove_module: Button


func _draw() -> void:
	super()
	draw_line(Vector2(390, 108), Vector2(390, 561), BORDER, 1)


func _ready() -> void:
	prepare_style()
	mouse_filter = MOUSE_FILTER_STOP
	title = heading("", Rect2(62, 18, 525, 42), 22)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	clock = label("", Rect2(580, 18, 95, 42), 21, ORANGE)
	summary = label("", Rect2(675, 18, 370, 42), 15, MINT)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("ГНЁЗДА  /  09", Rect2(54, 100, 175, 32), 14, ASH)
	count = label("", Rect2(182, 100, 187, 32), 14, MINT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Rack.ZONES.size():
		var y := 141 + i * 85
		var base := Panel.new()
		base.add_theme_stylebox_override("panel", box(TILE, BORDER, 8))
		place(base, Rect2(52, y, 319, 77))
		label(Rack.LABELS[i], Rect2(67, y + 6, 146, 34), 16)
		var stat := label("", Rect2(67, y + 38, 143, 25), 13, ASH)
		for j in 1 if i == 0 else 2:
			var index: int = Rack.START[i] + j
			var x := 221 + j * 72
			var btn := button("", Rect2(x, y + 7, 64, 63), select.bind(index))
			var badge := Badge.new()
			place(badge, Rect2(x + 6, y + 5, 52, 52))
			var number := label("", Rect2(x, y + 49, 64, 21), 11, ASH)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sockets.append({"button": btn, "badge": badge, "number": number, "stat": stat})
	selected_label = label("", Rect2(412, 98, 526, 36), 16, ORANGE)
	remove_module = button("Снять", Rect2(948, 98, 98, 34), clear_socket)
	remove_module.add_theme_font_size_override("font_size", 14)
	for i in 8:
		var x := 412 + i % 2 * 323
		var y := 141 + i / 2 * 108
		var btn := button("", Rect2(x, y, 311, 101), choose.bind(i))
		var badge := Badge.new()
		place(badge, Rect2(x + 10, y + 5, 43, 43))
		var heading := label("", Rect2(x + 65, y + 3, 237, 25), 17)
		var cost := label("", Rect2(x + 65, y + 26, 236, 22), 13, MINT)
		var info := label("", Rect2(x + 16, y + 49, 280, 48), 13, ASH)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		catalogue.append(
			{"button": btn, "badge": badge, "heading": heading, "cost": cost, "info": info}
		)
	tip = label("", Rect2(54, 590, 645, 62), 14, ASH)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button("Отмена", Rect2(715, 600, 126, 43), hide)
	paint(button("Применить", Rect2(852, 600, 192, 43), confirm), ORANGE, DARK)
	hide()


func open(p: Loadout, robot_name: String, plan = null, socket := 0, preview := -1) -> void:
	profile = p
	limited = plan != null
	chip_id = plan.choice if limited else (preview if preview >= 0 else p.choice)
	health = plan.health if limited else {}
	initial = plan.initial_modules if limited else p.modules
	draft = (plan.modules if limited else p.modules).copy()
	locked_memory = limited and plan.packed.size() < 3
	title.text = "МОДУЛИ   /   " + robot_name.to_upper()
	clock.visible = limited
	select(socket)
	show()
	get_viewport().gui_release_focus()


func select(index: int) -> void:
	pick = index
	refresh()


func clear_socket() -> void:
	choose(choices().find(Rack.EMPTY))


func choices() -> Array:
	return draft.options(pick) + [Rack.EMPTY]


func reason(id: int) -> String:
	if health.get(Rack.zone_at(pick), 1) <= 0:
		return "Деталь оторвана."
	if id == Rack.MEMORY and locked_memory:
		return "Память требует третьего чипа в комплекте до начала матча."
	if not draft.allows(pick, id):
		return "Этот модуль уже есть на выбранной детали."
	if (
		limited
		and draft.slots[pick] == initial.slots[pick]
		and id != initial.slots[pick]
		and draft.changes(initial) >= B.MODULE_SWAPS
	):
		return "Лимит замен исчерпан. Верните исходный модуль в одно из изменённых гнёзд."
	return ""


func choose(index: int) -> void:
	var id: int = choices()[index]
	if reason(id) != "":
		tip.text = reason(id)
		return
	draft.put(pick, id)
	refresh()


func active_for(rack: Rack) -> int:
	if limited and profile.pack().find(chip_id) >= rack.capacity():
		return profile.choice
	return chip_id


func projected_free(id: int) -> int:
	var trial := draft.copy()
	trial.put(pick, id)
	return profile.cpu() - profile.make_chip(active_for(trial)).load_mhz(trial)


func refresh() -> void:
	var changes := draft.changes(initial)
	var active := active_for(draft)
	var program := profile.make_chip(active)
	var total := program.load_mhz(draft)
	var delay := roundi(program.delay(profile.cpu(), draft) * 1000)
	summary.text = (
		"%d / %d МГц   ·   %s" % [total, profile.cpu(), balance_text(profile.cpu() - total)]
	)
	if delay:
		summary.text += "  +%d мс" % delay
	summary.add_theme_color_override("font_color", RED if delay else MINT)
	count.text = (
		"Замены   %d / %d" % [changes, B.MODULE_SWAPS]
		if limited
		else "Занято   %d / 9" % (9 - draft.slots.count(0))
	)
	for i in sockets.size():
		var cell: Dictionary = sockets[i]
		var id: int = draft.slots[i]
		var lost: bool = health.get(Rack.zone_at(i), 1) <= 0
		cell.button.disabled = lost
		var mount_slot: int = Rack.PARTS[i]
		cell.button.tooltip_text = (
			Rack.Kit.LABELS[mount_slot]
			+ "   ·   "
			+ draft.parts.label(mount_slot)
			+ "\n"
			+ (Rack.NAMES[id] + "   ·   " + Rack.INFO[id] if id else "Свободное гнездо")
		)
		var edge := (
			ORANGE if pick == i else (MINT if limited and initial.slots[i] != id else BORDER)
		)
		cell.button.add_theme_stylebox_override(
			"normal", box(Color("#422c20") if pick == i else DARK, edge, 7)
		)
		cell.badge.display(id)
		cell.badge.modulate.a = .25 if lost else 1.
		cell.number.text = Rack.MOUNTS[i] if i else Rack.Kit.SERIES[draft.parts.series(0)]
		var first: int = Rack.START[Rack.ZONES.find(Rack.zone_at(i))]
		var cost: int = Rack.MHZ[draft.slots[first]]
		if first > 0:
			cost += Rack.MHZ[draft.slots[first + 1]]
		cell.stat.text = "Отрыв" if lost else "%d МГц" % cost
	var slot: int = Rack.PARTS[pick]
	var series: String = Rack.Kit.SERIES[draft.parts.series(slot)]
	var grade: String = Rack.Kit.CLASSES[draft.parts.weight_class(slot)]
	selected_label.text = (
		"%s   /   %s   ·   %s   ·   %s"
		% [Rack.Kit.LABELS[slot], draft.parts.label(slot), grade, series]
	)
	var allowed := draft.options(pick)
	remove_module.disabled = not draft.slots[pick] or reason(Rack.EMPTY) != ""
	remove_module.tooltip_text = (
		reason(Rack.EMPTY)
		if remove_module.disabled
		else "После снятия   ·   " + balance_text(projected_free(Rack.EMPTY))
	)
	for i in catalogue.size():
		var card: Dictionary = catalogue[i]
		for node in card.values():
			node.visible = i < allowed.size()
		if i >= allowed.size():
			continue
		var y := 141 + i / 2 * (108 if pick == 0 else 142)
		card.button.position.y = y
		card.button.size.y = 101 if pick == 0 else 134
		card.badge.position.y = y + 5
		card.heading.position.y = y + 3
		card.cost.position.y = y + 26
		card.info.position.y = y + 49
		card.info.size.y = 51 if pick == 0 else 80
		card.info.add_theme_font_size_override("font_size", 13 if pick == 0 else 14)
		var id: int = allowed[i]
		var active_module: bool = draft.slots[pick] == id
		var problem := reason(id)
		var color := Color(Badge.COLORS[id])
		var kind := "Общий"
		if id == draft.special(pick):
			kind = grade + " вес"
		elif id == draft.signature():
			kind = "Серия «" + series + "»"
		elif id not in [Rack.PATCH, Rack.PLATE, Rack.FUSE]:
			kind = "Голова" if pick == 0 else ("Рука" if pick <= 4 else "Нога")
		card.badge.display(id)
		card.heading.text = ("✓  " if active_module else "") + Rack.NAMES[id]
		var free := projected_free(id) if problem.is_empty() else 0
		card.cost.text = (
			"%d МГц   ·   %s" % [Rack.MHZ[id], "Недоступно" if problem else balance_text(free)]
		)
		card.cost.add_theme_color_override("font_color", RED if problem else budget_color(free))
		card.info.text = Rack.INFO[id]
		card.button.tooltip_text = problem if problem else kind + "   ·   " + Rack.INFO[id]
		card.button.add_theme_stylebox_override(
			"normal",
			box(Color("#422c20") if active_module else TILE, color if active_module else BORDER, 8)
		)
	tip.text = (
		"%s   %d МГц   +   модули   %d МГц\n"
		% [profile.display_chip(active), total - draft.cost(), draft.cost()]
	)
	if active != chip_id:
		tip.text += (
			"Без памяти третий чип отключится. Активируется " + profile.display_chip(active) + "."
		)
	elif limited:
		tip.text += "До двух гнёзд за перерыв. Возврат исходного модуля отменяет замену."
	else:
		tip.text += "На карточках показан остаток МГц после замены. Первый модуль подобран по весу."


func confirm() -> void:
	applied.emit(draft.copy())
	hide()
