extends "res://scripts/TacticsPanel.gd"

const Roster = preload("res://scripts/FreeFight.gd")
const Portrait = preload("res://scripts/FighterPortrait.gd")
const EDGE := Color("#344653")
const BASE := Color("#162532")
const DARK := Color("#0a1119")
const MILK := Color("#fff4d9")
var host
var roster := Roster.new()
var mode_title: Label
var home: Control
var setup: Control
var hero := Portrait.new()
var nameplate: Label
var stats: Label
var cards: Array[Dictionary] = []
var rules: Array[Button] = []
var headline := FontVariation.new()
var compact := FontVariation.new()
var hotkeys: Array[Button] = []
var home_focus := 0


func build(stage) -> void:
	host = stage
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for font in [headline, compact]:
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = 1.15
	headline.spacing_glyph = 2
	home = page()
	mount = home
	hero.hero = true
	place(hero, Rect2(388, 0, 712, 680))
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel", box(Color("#09131cf2"), EDGE, 2))
	place(strip, Rect2(598, 553, 448, 84))
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	nameplate = bold("", Rect2(620, 560, 404, 38), 24, MILK)
	nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats = label("", Rect2(620, 597, 404, 26), 15, MUTED)
	var actions := [
		open_setup.bind(false),
		open_setup.bind(true),
		host.open_garage,
		host.open_editor,
		get_tree().quit
	]
	for i in 5:
		var y := 321 + i * 57
		var b := control(
			["СВОБОДНЫЙ БОЙ", "ТРЕНИРОВКА", "ГАРАЖ", "ЧИПЫ И МОДУЛИ", "ВЫХОД"][i],
			Rect2(56, y, 366, 54),
			actions[i]
		)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_font_override("font", compact)
		b.mouse_entered.connect(focus_action.bind(i))
		var key := label(["Пробел", "T", "G", "C", ""][i], Rect2(311, y, 90, 54), 14, MUTED)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hotkeys.append(b)
		b.set_meta("key", key)
	focus_action(0)
	label(
		"ВЕРСИЯ   " + ProjectSettings.get_setting("application/config/version"),
		Rect2(56, 609, 300, 30),
		13,
		MUTED
	)
	setup = page()
	mount = setup
	mode_title = bold("СВОБОДНЫЙ БОЙ", Rect2(42, 18, 470, 48), 28, MILK)
	control("Гараж   G", Rect2(705, 23, 148, 40), host.open_garage)
	control("Чипы и модули   C", Rect2(863, 23, 197, 40), host.open_editor)
	for i in 2:
		build_card(i)
	var vs := bold("VS", Rect2(494, 209, 112, 82), 50, MILK)
	vs.add_theme_font_override("font", headline)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 3:
		var x := 40 + i * 344
		label(["РАУНДЫ   N", "ДЛИТЕЛЬНОСТЬ   T", "АРЕНА   V"][i], Rect2(x, 476, 300, 26), 12, MUTED)
		control("‹", Rect2(x, 504, 42, 40), adjust.bind(i, -1))
		rules.append(control("", Rect2(x + 46, 504, 239, 40), adjust.bind(i, 1)))
		control("›", Rect2(x + 289, 504, 42, 40), adjust.bind(i, 1))
	control("‹   Меню    Esc", Rect2(40, 588, 161, 52), open_home)
	control("Случайный соперник", Rect2(212, 588, 238, 52), shuffle_rival)
	var start := control("НАЧАТЬ БОЙ     /     Пробел", Rect2(728, 588, 331, 52), launch)
	start.add_theme_font_override("font", compact)
	paint(start, GOLD, DARK)
	mount = null
	restore_format()
	open_home()


func bold(value: String, rect: Rect2, px: int, tint: Color) -> Label:
	var item := label(value, rect, px, tint)
	item.add_theme_font_override("font", compact)
	return item


func control(value: String, rect: Rect2, callback: Callable) -> Button:
	var btn := button(value, rect, callback)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	paint(btn, BASE, TEXT)
	return btn


func focus_action(index: int) -> void:
	home_focus = wrapi(index, 0, hotkeys.size())
	for i in hotkeys.size():
		var active := i == home_focus
		var btn := hotkeys[i]
		var key: Label = btn.get_meta("key")
		var style := box(GOLD if active else BASE, GOLD if active else EDGE, 2)
		style.content_margin_left = 20
		for state in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(state, style)
		for state in ["font_color", "font_hover_color", "font_pressed_color"]:
			btn.add_theme_color_override(state, DARK if active else MILK)
		key.add_theme_color_override("font_color", DARK if active else MUTED)


func build_card(side: int) -> void:
	var x := 40 + 548 * side
	var tint := GOLD if side == 0 else RED
	var portrait := Portrait.new()
	place(portrait, Rect2(x + 1, 87, 469, 235))
	bold("01   /   ЯНТАРЬ" if side == 0 else "02   /   РУБИН", Rect2(x + 16, 94, 210, 26), 13, tint)
	var source := label("", Rect2(x + 233, 94, 222, 26), 13, TEXT)
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	control("‹", Rect2(x + 1, 322, 46, 46), cycle.bind(side, -1))
	var select := OptionButton.new()
	select.fit_to_longest_item = false
	select.clip_text = true
	select.add_theme_font_size_override("font_size", 19)
	select.add_theme_font_override("font", compact)
	select.focus_mode = Control.FOCUS_NONE
	select.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	paint(select, BASE, tint)
	place(select, Rect2(x + 51, 322, 369, 46))
	select.item_selected.connect(selected.bind(side))
	control("›", Rect2(x + 424, 322, 46, 46), cycle.bind(side, 1))
	var main := label("", Rect2(x + 13, 374, 450, 28), 16, TEXT)
	var sub := label("", Rect2(x + 13, 402, 450, 27), 15, MUTED)
	var origin := label("", Rect2(x + 13, 430, 450, 22), 13, MUTED)
	cards.append(
		{
			"portrait": portrait,
			"select": select,
			"main": main,
			"sub": sub,
			"source": source,
			"origin": origin
		}
	)


func temporary_sides() -> Array:
	if home.visible:
		return [false, false]
	return [roster.guests[0] != null, roster.guests[1] != null]


func fighters() -> Array:
	return roster.pair(host.loadouts) if setup.visible else host.loadouts


func open_home() -> void:
	home.show()
	setup.hide()
	focus_action(0)
	enter()


func open_setup(practice := false) -> void:
	host.training = practice
	mode_title.text = "ТРЕНИРОВКА" if practice else "СВОБОДНЫЙ БОЙ"
	home.hide()
	setup.show()
	enter()


func enter() -> void:
	get_tree().paused = true
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	show()
	refresh()
	queue_redraw()


func refresh() -> void:
	if home.visible:
		var first: Loadout = host.loadouts[0]
		hero.pose(first.kit, false)
		nameplate.text = Roster.title(first, 0).to_upper()
		stats.text = (
			"%.1f кг    /    %d МГц    /    %s"
			% [first.kit.total(), first.cpu(), Loadout.chip_name(first.choice)]
		)
		return
	roster.archive = preload("res://scripts/Garage.gd").read_archive(host.save_path)
	for i in 2:
		if roster.selection[i] not in roster.ids():
			roster.choose(i, 0)
		show_card(i)
	show_rules()


func show_card(i: int) -> void:
	var card := cards[i]
	var p: Loadout = fighters()[i]
	var guest: bool = roster.guests[i] != null
	var select: OptionButton = card.select
	select.clear()
	var chosen: int = roster.selection[i]
	var count := Roster.PRESETS.size()
	for id in roster.ids():
		var item := ""
		if id == 0:
			item = Roster.title(host.loadouts[i], i) + "   ·   Мой гараж"
		elif id <= count:
			item = (
				Roster.PRESETS[id - 1][0] + "   ·   " + Program.PRESETS[Roster.PRESETS[id - 1][2]]
			)
		else:
			item = (
				Roster.title(roster.archive[id - count - 1], i) + "   ·   Слот %02d" % (id - count)
			)
		select.add_item(item, id)
	select.select(select.get_item_index(chosen))
	select.text = Roster.title(p, i)
	var details := PackedStringArray()
	if p.choice < Program.DESCRIPTIONS.size():
		details.append(Program.DESCRIPTIONS[p.choice])
	for socket in p.modules.slots.size():
		var id: int = p.modules.slots[socket]
		if id:
			details.append(
				"%s   ·   %s" % [Loadout.Rack.LABELS[(socket + 1) / 2], Loadout.Rack.NAMES[id]]
			)
	select.tooltip_text = "\n".join(details)
	card.portrait.pose(p.kit, i == 1)
	card.source.text = (
		("СЛОТ %02d" % (chosen - count))
		if chosen > count
		else ("ГОТОВАЯ СБОРКА" if guest else "МОЙ ГАРАЖ")
	)
	var chip := p.make_chip()
	var cost := chip.load_mhz(p.modules)
	card.main.text = (
		"%.1f кг    /    %d HP    /    ЦПУ  %d из %d МГц"
		% [p.kit.total(), p.kit.total(true), cost, p.cpu()]
	)
	var delay := roundi(chip.delay(p.cpu(), p.modules) * 1000)
	card.sub.text = (
		"%s    ·    Модулей %d"
		% [Loadout.chip_name(p.choice), p.modules.slots.size() - p.modules.slots.count(0)]
	)
	if delay:
		card.sub.text += "    ·    +%d мс" % delay
	card.sub.add_theme_color_override("font_color", RED if delay else MUTED)
	card.origin.text = "Правки действуют до смены бойца" if guest else "Правки сохраняются в гараже"


func selected(index: int, side: int) -> void:
	var id: int = cards[side].select.get_item_id(index)
	if roster.selection[side] != id:
		roster.choose(side, id)
	show_card(side)


func cycle(side: int, step: int) -> void:
	var choices := roster.ids()
	var next := wrapi(choices.find(roster.selection[side]) + step, 0, choices.size())
	selected(next, side)


func shuffle_rival() -> void:
	var choices := roster.ids()
	choices.erase(0)
	choices.erase(roster.selection[0])
	choices.erase(roster.selection[1])
	roster.choose(1, choices.pick_random())
	show_card(1)


func adjust(rule: int, step: int) -> void:
	match rule:
		0:
			host.rounds = wrapi(host.rounds + step, 1, B.MAX_ROUNDS + 1)
		1:
			host.length_index = wrapi(host.length_index + step, 0, B.ROUND_LENGTHS.size())
		2:
			host.change_venue()
	show_rules()


func show_rules() -> void:
	rules[0].text = str(host.rounds)
	rules[1].text = "%d с" % B.ROUND_LENGTHS[host.length_index]
	rules[2].text = "Док 07" if host.dock.visible else "Цех"


func restore_format() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(host.save_path + ".match") != OK:
		return
	var rounds = cfg.get_value("match", "rounds", 3)
	var length = cfg.get_value("match", "seconds", 30)
	if rounds is int and rounds in range(1, B.MAX_ROUNDS + 1):
		host.rounds = rounds
	if (length is float or length is int) and length in B.ROUND_LENGTHS:
		host.length_index = B.ROUND_LENGTHS.find(length)
	var dock = cfg.get_value("match", "dock", true)
	if dock is bool and not dock:
		host.change_venue()


func launch() -> void:
	host.start_pressed()


func enter_ring() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("match", "rounds", host.rounds)
	cfg.set_value("match", "seconds", B.ROUND_LENGTHS[host.length_index])
	cfg.set_value("match", "dock", host.dock.visible)
	if cfg.save(host.save_path + ".match") != OK:
		push_warning("Не удалось сохранить формат свободного боя")
	hide()
	get_tree().paused = false


func handle(key: Key, reverse: bool) -> void:
	if key == KEY_G:
		host.open_garage()
	elif key == KEY_C:
		host.open_editor()
	elif home.visible:
		match key:
			KEY_SPACE:
				open_setup()
			KEY_T:
				open_setup(true)
			KEY_UP, KEY_DOWN:
				focus_action(home_focus + (1 if key == KEY_DOWN else -1))
			KEY_ENTER, KEY_KP_ENTER:
				hotkeys[home_focus].pressed.emit()
	else:
		match key:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				launch()
			KEY_ESCAPE:
				open_home()
			KEY_N, KEY_T, KEY_V:
				adjust([KEY_N, KEY_T, KEY_V].find(key), -1 if reverse else 1)
			KEY_LEFT, KEY_RIGHT:
				cycle(0 if reverse else 1, 1 if key == KEY_RIGHT else -1)


func wordmark(word: String, y: float, px: int, tint: Color) -> void:
	var width := headline.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_set_transform_matrix(
		Transform2D(Vector2(388. / width, 0), Vector2(-.18, 1), Vector2(49, y))
	)
	draw_string(headline, Vector2.ZERO, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), DARK)
	if home.visible:
		draw_colored_polygon(
			PackedVector2Array(
				[Vector2(661, 0), Vector2(1100, 0), Vector2(1100, 680), Vector2(459, 680)]
			),
			Color("#1a2934")
		)
		for i in 28:
			var x := 669. + i * 24.
			draw_line(Vector2(x, 0), Vector2(x - 202, 680), Color("#223341"), 1)
		for i in 3:
			var x := 665. + i * 38.
			draw_line(
				Vector2(x, 0), Vector2(x - 202, 680), Color("#b47027") if i == 0 else GOLD, 26, true
			)
		draw_arc(Vector2(801, 308), 258, 0, TAU, 100, Color("#4c6069"), 2, true)
		draw_arc(Vector2(801, 308), 273, -1.45, .75, 72, Color("#ffc062"), 5, true)
		for i in 72:
			var d := Vector2.from_angle(i * TAU / 72.)
			draw_line(
				Vector2(801, 308) + d * 254,
				Vector2(801, 308) + d * (241 if i % 6 == 0 else 248),
				Color("#546b77"),
				2,
				true
			)
		draw_line(Vector2(56, 72), Vector2(438, 72), GOLD, 4)
		wordmark("TASTE OF", 160, 87, MILK)
		wordmark("METAL", 278, 133, GOLD)
	else:
		for i in 2:
			var x := 40 + i * 548
			var tint := GOLD if i == 0 else RED
			draw_rect(Rect2(x, 86, 471, 374), Color("#101c27"))
			draw_rect(Rect2(x, 86, 471, 236), Color("#212829") if i == 0 else Color("#2c2329"))
			for j in 3:
				var p := Vector2(x + 157 + 77 * j, 86)
				draw_colored_polygon(
					PackedVector2Array(
						[p, p + Vector2(51, 0), p + Vector2(-23, 236), p + Vector2(-74, 236)]
					),
					Color(tint, .14)
				)
			draw_rect(Rect2(x, 86, 471, 374), EDGE, false)
			draw_rect(Rect2(x, 83, 471, 4), tint)
		draw_line(Vector2(40, 567), Vector2(1059, 567), EDGE, 1)
