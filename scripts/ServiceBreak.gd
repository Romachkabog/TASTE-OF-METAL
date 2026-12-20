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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), Color("#040912cc"))
	draw_style_box(box(Color("#101e29"), Color("#466274"), 12), Rect2(125, top, 850, height))
	draw_rect(Rect2(155, top + 81, 790, 4), Color("#243746"))
	draw_rect(Rect2(155, top + 81, 790 * seconds / B.EMERGENCY_SECONDS, 4), MINT)
	for n in rows.size():
		var y := top + 141 + 82 * n
		draw_style_box(box(Color("#172938")), Rect2(155, y, 790, 72))
		draw_rect(Rect2(155, y + 9, 4, 54), GOLD if rows[n].index == 0 else RED)


func open_if_needed(bots: Array, names: Array, private_stats := false) -> bool:
	rows.clear()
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
			rows.append(
				{"index": i, "group": group, "hp": hp, "side": int(hp[1] > hp[0]), "buttons": []}
			)
	if rows.is_empty():
		return false
	seconds = B.EMERGENCY_SECONDS
	height = 234. + rows.size() * 82.
	top = (680 - height) / 2
	if sheet:
		sheet.free()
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
			GOLD if row.index == 0 else RED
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
				if not private_stats:
					btn.text += "    %d HP" % row.hp[side]
		pick(n, row.side)
	var bottom := top + height
	label("По таймеру запустятся выделенные приводы.", Rect2(155, bottom - 72, 460, 44), 15, MUTED)
	var resume := button("Запустить  [Пробел]", Rect2(675, bottom - 72, 270, 44), confirmed.emit)
	resume.focus_mode = FOCUS_NONE
	paint(resume, MINT, INK)
	mount = null
	show()
	tick(0.)
	return true


func pick(n: int, side: int) -> void:
	var row := rows[n]
	if row.hp[side] <= 0:
		return
	row.side = side
	for i in 2:
		if row.hp[i] > 0:
			paint(
				row.buttons[i], GOLD if i == side else Color("#263e52"), INK if i == side else TEXT
			)


func handle(key: Key) -> void:
	if key == KEY_SPACE or key == KEY_ENTER:
		confirmed.emit()
	elif key >= KEY_1 and key < KEY_1 + selection.size():
		selection[key - KEY_1].pressed.emit()


func tick(dt: float) -> void:
	seconds = maxf(0., seconds - dt)
	timer.text = "%02d с" % ceili(seconds)
	queue_redraw()
	if seconds < .000001:
		confirmed.emit()


func apply(bots: Array) -> void:
	for row in rows:
		bots[row.index].restart(PAIRS[row.group][row.side])
	rows.clear()
	hide()
