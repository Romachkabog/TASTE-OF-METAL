extends "res://scripts/TacticsPanel.gd"

# Freeze the current contact and the referee's clocks. Only the choice of
# drives is edited here. The coach's plans and repair points stay untouched.
signal confirmed
const PAIRS := [[&"ArmL", &"ArmR"], [&"LegL", &"LegR"]]
const TITLES := ["Руки", "Ноги"]
var seconds := 0.
var rows: Array[Dictionary] = []
var timer: Label
var sheet: Control
var top := 0.
var height := 0.
var selection: Array[Button] = []
var handoff := preload("res://scripts/PassScreen.gd").new()
var pending: Array[Dictionary] = []
var chosen: Array[Dictionary] = []
var names: Array
var order: Array
var active := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(handoff)
	handoff.accepted.connect(open_turn)
	hide()


func _draw() -> void:
	if handoff.visible:
		return
	draw_rect(Rect2(0, 0, 1100, 680), Color("#040912cc"))
	draw_style_box(box(Color("#111214"), Color("#466274"), 12), Rect2(125, top, 850, height))
	draw_rect(Rect2(155, top + 81, 790, 4), Color("#26282b"))
	draw_rect(Rect2(155, top + 81, 790 * seconds / B.EMERGENCY_SECONDS, 4), MINT)
	for n in rows.size():
		var y := top + 141 + 82 * n
		draw_style_box(box(Color("#26282b")), Rect2(155, y, 790, 72))
		draw_rect(Rect2(155, y + 9, 4, 54), AMBER if rows[n].index == 0 else RED)


func open_if_needed(bots: Array, titles: Array, players := []) -> bool:
	if visible:
		return true
	pending.clear()
	for i in 2:
		var bot = bots[i]
		if bot.disabled or bot.faults.is_empty():
			continue
		for group in PAIRS.size():
			var pair: Array = PAIRS[group]
			if bot.working(pair[0]) or bot.working(pair[1]):
				continue
			var hp := [bot.hp[pair[0]], bot.hp[pair[1]]]
			if hp[0] + hp[1] == 0:
				continue
			pending.append(
				{"index": i, "group": group, "hp": hp, "side": int(hp[1] > hp[0]), "buttons": []}
			)
	if pending.is_empty():
		return false
	order = players.duplicate()
	names = titles.duplicate()
	chosen.clear()
	show()
	next_turn()
	return true


func next_turn() -> void:
	seconds = B.EMERGENCY_SECONDS
	active = -1
	if order.is_empty():
		open_turn()
		return
	for player in 2:
		var side := order.find(player)
		for row in pending:
			if row.index == side:
				active = side
				handoff.present(player, side, true)
				queue_redraw()
				return


func open_turn() -> void:
	if not visible or pending.is_empty() or not rows.is_empty():
		return
	handoff.hide()
	for row in pending.duplicate():
		if active < 0 or row.index == active:
			rows.append(row)
			pending.erase(row)
	height = 234. + rows.size() * 82.
	top = (680 - height) / 2
	sheet = page()
	mount = sheet
	selection.clear()
	label("ЭКСТРЕННЫЙ ПЕРЕРЫВ", Rect2(155, top + 16, 510, 52), 26)
	timer = label("", Rect2(735, top + 16, 210, 52), 28, MINT)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label(
		"Выберите по одному приводу в каждой строке. Перезапуск не восстанавливает HP.",
		Rect2(155, top + 93, 795, 39),
		16,
		MUTED
	)
	for n in rows.size():
		var row := rows[n]
		var y := top + 141 + 82 * n
		var title := label(
			names[row.index].to_upper(),
			Rect2(175, y + 6, 200, 30),
			17,
			AMBER if row.index == 0 else RED
		)
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label(TITLES[row.group] + " · отказ", Rect2(175, y + 34, 200, 28), 14, MUTED)
		for side in 2:
			var name := "Левая" if side == 0 else "Правая"
			var btn := button("", Rect2(385 + 277 * side, y + 12, 265, 48), pick.bind(n, side))
			btn.focus_mode = FOCUS_NONE
			row.buttons.append(btn)
			if row.hp[side] == 0:
				btn.text = name + " · оторвана"
				btn.disabled = true
			else:
				selection.append(btn)
				btn.text = "[%d]  %s" % [selection.size(), name]
				if order.is_empty():
					btn.text += "    %d HP" % row.hp[side]
		pick(n, row.side)
	var bottom := top + height
	label("По таймеру запустятся выделенные приводы.", Rect2(155, bottom - 72, 460, 44), 15, MUTED)
	var resume := button("Подтвердить  [Пробел]", Rect2(675, bottom - 72, 270, 44), finish_turn)
	resume.focus_mode = FOCUS_NONE
	paint(resume, MINT, INK)
	mount = null
	tick(0.)


func finish_turn() -> void:
	if handoff.visible or rows.is_empty():
		return
	for row in rows:
		chosen.append({"index": row.index, "zone": PAIRS[row.group][row.side]})
	rows.clear()
	selection.clear()
	sheet.hide()
	sheet.queue_free()
	if pending.is_empty():
		confirmed.emit()
	else:
		next_turn()


func pick(n: int, side: int) -> void:
	if n < 0 or n >= rows.size():
		return
	var row := rows[n]
	if row.hp[side] <= 0:
		return
	row.side = side
	for i in 2:
		if row.hp[i] > 0:
			paint(
				row.buttons[i], GOLD if i == side else Color("#26282b"), INK if i == side else TEXT
			)


func handle(key: Key) -> void:
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if handoff.visible:
			open_turn()
		else:
			finish_turn()
	elif key >= KEY_1 and key < KEY_1 + selection.size():
		selection[key - KEY_1].pressed.emit()


func tick(dt: float) -> void:
	if handoff.visible or rows.is_empty():
		return
	seconds = maxf(0., seconds - dt)
	timer.text = "%02d с" % ceili(seconds)
	queue_redraw()
	if seconds < .000001:
		finish_turn()


# Do not change either robot until all coaches have committed.
func apply(bots: Array) -> bool:
	if chosen.is_empty() or not pending.is_empty() or not rows.is_empty():
		return false
	for choice in chosen:
		bots[choice.index].restart(choice.zone)
	chosen.clear()
	hide()
	return true
