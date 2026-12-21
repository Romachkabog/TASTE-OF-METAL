extends "res://scripts/TacticsPanel.gd"

signal watch(index: int)
var watch_button: Button
const LIMIT := 6
var rounds: Array
var names: Array
var public_only := false
var index := -1
var side := 0
var offset := 0
var period: Label
var tabs: Array[Button] = []
var values := []
var heading: Label
var grid := []
var arrows: Array[Button] = []
var page_text: Label
var note: Label


func _draw() -> void:
	frame()
	for i in 2:
		var x := 52 + i * 510
		draw_style_box(box(Color("#232528")), Rect2(x, 103, 486, 151))
		draw_rect(Rect2(x, 103, 486, 3), AMBER if i == 0 else RED)
	for i in 6:
		draw_rect(
			Rect2(54, 334 + i * 39, 992, 37), Color("#1a1b1d") if i % 2 == 0 else Color("#1a1b1d")
		)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label("РАЗБОР БОЯ", Rect2(53, 29, 370, 44), 24)
	watch_button = button("", Rect2(442, 32, 237, 39), watch_current)
	paint(watch_button, Color("#4c3220"), GOLD)
	button("‹", Rect2(695, 32, 49, 39), change_round.bind(-1))
	period = label("", Rect2(746, 32, 246, 39), 16, MINT)
	period.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("›", Rect2(996, 32, 49, 39), change_round.bind(1))
	for i in 2:
		var x := 67 + i * 510
		var tab := button("", Rect2(x, 115, 223, 32), choose.bind(i))
		tab.clip_text = true
		tabs.append(tab)
		var data := []
		for row in 5:
			var field := label(
				"",
				Rect2(
					x + 235 if row == 0 else x,
					115 if row == 0 else 127 + row * 24,
					219 if row == 0 else 462,
					32 if row == 0 else 24
				),
				14,
				TEXT
			)
			if row == 0:
				field.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			data.append(field)
		values.append(data)
	heading = label("", Rect2(56, 260, 725, 38), 17, GOLD)
	arrows.append(button("‹", Rect2(854, 263, 38, 33), turn.bind(-1)))
	page_text = label("", Rect2(895, 263, 109, 33), 14, MUTED)
	page_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrows.append(button("›", Rect2(1007, 263, 38, 33), turn.bind(1)))
	var columns := ["КАРТОЧКА  /  ДЕЙСТВИЕ", "ОПРОСЫ", "ВЫБОРЫ", "УДАРЫ", "ЧИСТО", "В БЛОК", "УРОН"]
	for row in range(-1, LIMIT):
		var line := []
		for j in columns.size():
			var item := label(
				columns[j] if row < 0 else "",
				Rect2(
					67 if j == 0 else 419 + 104 * (j - 1),
					299 if row < 0 else 334 + row * 39,
					347 if j == 0 else 102,
					35
				),
				13 if row < 0 else 15,
				MUTED if row < 0 else TEXT
			)
			item.horizontal_alignment = (
				HORIZONTAL_ALIGNMENT_LEFT if j == 0 else HORIZONTAL_ALIGNMENT_CENTER
			)
			item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			item.mouse_filter = MOUSE_FILTER_PASS
			line.append(item)
		grid.append(line)
	note = label("", Rect2(54, 590, 803, 62), 14, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paint(button("К итогам   Esc", Rect2(874, 600, 171, 44), hide), MINT, INK)
	hidden.connect(clear)
	hide()


func watch_current() -> void:
	if watch_button.is_visible_in_tree():
		watch.emit(index)


func clear() -> void:
	rounds = []
	names = []
	for line in grid.slice(1):
		for item in line:
			item.text = ""
			item.tooltip_text = ""


func open(history: Array, titles: Array, shared: bool) -> void:
	if history.is_empty():
		return
	clear()
	rounds = history
	names = titles
	public_only = shared
	index = -1
	show()
	choose(0)


func choose(i: int) -> void:
	side = i
	offset = 0
	refresh()


func change_round(step: int) -> void:
	index = wrapi(index + step, -1, rounds.size())
	choose(side)


func turn(step: int) -> void:
	offset = maxi(0, offset + step * LIMIT)
	refresh()


func handle(key: Key) -> void:
	match key:
		KEY_F:
			watch_current()
		KEY_ESCAPE, KEY_B:
			hide()
		KEY_LEFT, KEY_RIGHT:
			change_round(1 if key == KEY_RIGHT else -1)
		KEY_1, KEY_2:
			if not public_only:
				choose(key - KEY_1)
		KEY_PAGEUP, KEY_PAGEDOWN:
			turn(1 if key == KEY_PAGEDOWN else -1)


func summary(i: int, selected: Array) -> void:
	var total := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var peak := 0.
	var impulse := 0.
	var heat := 0.
	for pair in selected:
		var ai = pair[i]
		var s = ai.stats
		var nums := [
			ai.strikes,
			s.clean,
			s.misses,
			s.blocked,
			pair[1 - i].stats.blocked,
			s.falls,
			s.faults,
			s.followups,
			s.follow_hits,
			ai.bursts
		]
		for k in nums.size():
			total[k] += nums[k]
		peak = maxf(peak, s.peak)
		impulse += s.impulse
		heat = maxf(heat, s.heat)
	var v: Array = values[i]
	v[0].text = "Чисто  %d из %d" % [total[1], total[0]]
	v[1].text = "Промахи  %d     В блок  %d     Отбито  %d" % [total[2], total[3], total[4]]
	v[2].text = (
		"Импульс   %.1f средний    /    %.1f пик   Н·с"
		% [impulse / maxi(1, total[1] + total[3]), peak]
	)
	v[3].text = "Падения  %d     Рывки  %d" % [total[5], total[9]]
	if not public_only:
		v[3].text += "     Отказы  %d     ЦПУ  %.1f%%" % [total[6], heat]
	v[4].text = (
		"Продолжения комбо   %d чисто из %d" % [total[8], total[7]]
		if not public_only
		else "Тактика игрока скрыта"
	)


func refresh() -> void:
	var selected := rounds if index < 0 else [rounds[index]]
	watch_button.text = (
		"[F]  Смотреть матч" if index < 0 else "[F]  С начала раунда %d" % (index + 1)
	)
	period.text = "Весь матч" if index < 0 else "Раунд %d из %d" % [index + 1, rounds.size()]
	for i in 2:
		var tint := AMBER if i == 0 else RED
		tabs[i].text = names[i] if public_only else "[%d]  %s" % [i + 1, names[i]]
		paint(
			tabs[i],
			tint if i == side and not public_only else INK,
			INK if i == side and not public_only else tint
		)
		tabs[i].mouse_filter = MOUSE_FILTER_IGNORE if public_only else MOUSE_FILTER_STOP
		summary(i, selected)
	if public_only:
		heading.text = "ЛОКАЛЬНЫЙ PvP    /    ОБМЕН УДАРАМИ"
		public_rows(selected)
	else:
		heading.text = "ПРАВИЛА    /    " + names[side].to_upper()
		rules(selected)
	note.text = "Стрелки ← → переключают раунды. Прерванные атаки могут остаться без исхода."
	if not public_only:
		note.text += " Наведите на действие, чтобы увидеть условие. ЦПУ показывает пик нагрева."


func display_rows(rows: Array, headers: Array) -> void:
	offset = mini(offset, maxi(0, rows.size() - 1) / LIMIT * LIMIT)
	arrows[0].disabled = offset == 0
	arrows[1].disabled = offset + LIMIT >= rows.size()
	page_text.text = "%d / %d" % [offset / LIMIT + 1, maxi(1, ceili(float(rows.size()) / LIMIT))]
	for j in headers.size():
		grid[0][j].text = headers[j]
	for i in LIMIT:
		var data: Array = rows[offset + i] if offset + i < rows.size() else []
		for j in headers.size():
			var field: Label = grid[i + 1][j]
			field.text = str(data[j]) if data else ""
			field.tooltip_text = data[7] if data and j == 0 else ""
			field.add_theme_color_override("font_color", MINT if j == 4 else TEXT)


func public_rows(selected: Array) -> void:
	var rows := []
	for n in selected.size():
		var pair: Array = selected[n]
		for i in 2:
			var ai = pair[i]
			var s = ai.stats
			var number := index + 1 if index >= 0 else n + 1
			rows.append(
				[
					"Раунд %d    /    %s" % [number, names[i]],
					ai.strikes,
					s.misses,
					s.blocked,
					s.clean,
					pair[1 - i].stats.blocked,
					s.falls,
					""
				]
			)
	display_rows(rows, ["БОЕЦ", "УДАРЫ", "ПРОМАХИ", "В БЛОК", "ЧИСТО", "ОТБИТО", "ПАДЕНИЯ"])


func rules(selected: Array) -> void:
	var entries := {}
	for pair in selected:
		var ai = pair[side]
		var s = ai.stats
		for k in ai.cpu.active:
			var slot: Dictionary = ai.program.slots[k]
			var action: String = Program.ACTIONS[slot.action]
			if slot.combo:
				action = ai.program.combos[slot.combo - 1].title
			var key := str([k, slot, ai.program.combos[slot.combo - 1] if slot.combo else null])
			if not entries.has(key):
				entries[key] = [
					"%02d    %s" % [k + 1, action],
					0,
					0,
					0,
					0,
					0,
					0,
					Program.describe(slot) + " → " + action
				]
			var line: Array = entries[key]
			var values_now := [
				ai.cpu.checks[k],
				ai.activations[k],
				s.starts.get(k, 0),
				s.hits.get(k, 0),
				s.guards.get(k, 0),
				s.damage.get(k, 0)
			]
			for n in values_now.size():
				line[n + 1] += values_now[n]
	var rows := entries.values()
	rows.sort_custom(func(a, b): return a[2] > b[2] if a[2] != b[2] else a[0] < b[0])
	display_rows(
		rows, ["КАРТОЧКА  /  ДЕЙСТВИЕ", "ОПРОСЫ", "ВЫБОРЫ", "УДАРЫ", "ЧИСТО", "В БЛОК", "УРОН"]
	)
