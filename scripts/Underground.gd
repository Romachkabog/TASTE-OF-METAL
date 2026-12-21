extends "res://scripts/TacticsPanel.gd"

const Portrait = preload("res://scripts/FighterPortrait.gd")
const Roster = preload("res://scripts/FreeFight.gd")
const PAPER := Color("#fff9ed")
const ORANGE := Color("#ff7019")
const COAL := Color("#140e09")
enum Page { HOME, FIGHT, REPLAY, SETTINGS, EXIT }

var lobby
var host
var hero := Portrait.new()
var nameplate: Label
var stats: Label
const GUIDE := [
	"Свободный бой  /  Локальный PvP",
	"Детали  /  Библиотека  /  Выход и победа",
	"Стойка  /  Тактика  /  Комбо  /  Модули",
	"Упражнения  /  Сравнение тактик  /  Механик",
	"Последний бой  /  Хайлайты",
	"Музыка  /  Звуки кнопок  /  Анимация меню",
	"Выход с подтверждением"
]
var guide: Label
var version: Label
var heading: Label
var description: Label
var display: Font
var italic := FontVariation.new()
var items: Array[Button] = []
var selected := 0
var section := Page.HOME
var active_count := 0
var background: Texture2D
var music := AudioStreamPlayer.new()
var click := AudioStreamPlayer.new()
var settings := ConfigFile.new()
var motion := true
var clock := 0.


func build(parent, stage) -> void:
	lobby = parent
	host = stage
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	display = ThemeDB.fallback_font
	add_child(music)
	add_child(click)
	if DisplayServer.get_name() != "headless":
		background = load("res://ui/Foundry.jpg")
		display = load("res://ui/RussoOne-Regular.ttf")
		music.stream = load("res://audio/foundry.ogg")
		click.stream = load("res://audio/latch.ogg")
		music.volume_db = -14
		click.volume_db = -14
	italic.base_font = display
	italic.variation_transform = Transform2D(Vector2(.91, .18), Vector2(0, 1), Vector2.ZERO)
	settings.load(host.save_path + ".menu")
	hero.hero = true
	place(hero, Rect2(423, 0, 710, 680))
	hero.tooltip_text = "Перетащите мышью, чтобы повернуть робота. Двойной щелчок вернёт исходный ракурс."
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("#09060500"), Color("#090605ed")])
	shade.fill_to = Vector2.DOWN
	var fade := TextureRect.new()
	fade.texture = shade
	fade.mouse_filter = MOUSE_FILTER_IGNORE
	place(fade, Rect2(0, 480, 1100, 200))
	nameplate = label("", Rect2(566, 564, 470, 52), 36, PAPER)
	nameplate.add_theme_font_override("font", italic)
	stats = label("", Rect2(566, 615, 470, 30), 16, PAPER)
	for info in [nameplate, stats]:
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_theme_constant_override("shadow_offset_y", 2)
		info.add_theme_color_override("font_shadow_color", Color.BLACK)
	heading = label("", Rect2(65, 243, 430, 45), 23, ORANGE)
	heading.add_theme_font_override("font", italic)
	description = label("", Rect2(65, 292, 423, 62), 17, PAPER)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in 7:
		var b := Button.new()
		b.flat = true
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		place(b, Rect2(43, 0, 401, 50))
		items.append(b)
		b.draw.connect(draw_item.bind(i))
		b.mouse_entered.connect(focus_item.bind(i))
		b.pressed.connect(activate.bind(i))
	guide = label("", Rect2(66, 626, 480, 30), 16, PAPER)
	version = label(
		"v" + str(ProjectSettings.get_setting("application/config/version")),
		Rect2(66, 626, 160, 30),
		14,
		Color("#bfafa0")
	)
	visibility_changed.connect(sync_audio)
	host.replay.visibility_changed.connect(sync_audio)
	apply_settings()
	navigate(Page.HOME)


func refresh(first: Loadout) -> void:
	hero.pose(first.kit, false)
	nameplate.text = Roster.title(first, 0).to_upper()
	stats.text = (
		"%.1f кг    /    %d МГц    /    %s"
		% [first.kit.total(), first.cpu(), first.display_chip(first.choice)]
	)


func _exit_tree() -> void:
	music.stop()
	click.stop()


func sync_audio() -> void:
	if not music.stream or not is_inside_tree():
		return
	var enabled: bool = is_visible_in_tree() and not host.replay.visible and enabled_option("music")
	if enabled != music.playing:
		if enabled:
			music.play()
		else:
			music.stop()


func enabled_option(option: String) -> bool:
	return settings.get_value("menu", option, true) == true


func apply_settings() -> void:
	motion = enabled_option("motion")
	hero.set_process(motion)
	set_process(motion)
	queue_redraw()
	sync_audio()


func tick(pitch: float) -> void:
	if click.stream and enabled_option("sound"):
		click.pitch_scale = pitch
		click.play()


func navigate(next: Page, index := 0) -> void:
	section = next
	heading.text = ["", "НА РИНГ", "ПОВТОРЫ", "НАСТРОЙКИ", "ВЫЙТИ ИЗ ИГРЫ?"][section]
	var labels := []
	var hints := []
	description.text = ""
	match section:
		Page.HOME:
			labels = [
				"НА РИНГ", "ГАРАЖ", "ЧИПЫ И МОДУЛИ", "ТРЕНИРОВКА", "ПОВТОРЫ", "НАСТРОЙКИ", "ВЫХОД"
			]
			hints = ["›", "G", "C", "T", "R", "S", ""]
		Page.FIGHT:
			description.text = "Сразись с роботом из гаража или сыграй вдвоём за одним компьютером."
			labels = ["СВОБОДНЫЙ БОЙ", "ЛОКАЛЬНЫЙ PVP", "НАЗАД"]
			hints = ["ПРОБЕЛ", "P", "ESC"]
		Page.SETTINGS:
			description.text = "Звук и движение главного меню. Изменения сохраняются автоматически."
			labels = ["МУЗЫКА", "ЗВУКИ КНОПОК", "АНИМАЦИЯ МЕНЮ", "НАЗАД"]
			for option in ["music", "sound", "motion"]:
				hints.append("ВКЛ" if enabled_option(option) else "ВЫКЛ")
			hints.append("ESC")
		Page.REPLAY:
			var last = host.replay.last_match
			if last:
				description.text = "Последний бой за этот запуск\n%s  /  %s" % last.names
				labels = ["ВЕСЬ БОЙ", "ХАЙЛАЙТЫ", "НАЗАД"]
				hints = ["F", "L", "ESC"]
			else:
				description.text = "Заверши бой, чтобы посмотреть его целиком или увидеть лучшие моменты."
				labels = ["НАЗАД"]
				hints = ["ESC"]
		Page.EXIT:
			description.text = "Повтор последнего боя доступен только до выхода из игры."
			labels = ["ОСТАТЬСЯ", "ВЫЙТИ"]
			hints = ["ESC", ""]
	active_count = labels.size()
	selected = index
	guide.visible = section == Page.HOME
	version.visible = not guide.visible
	guide.text = GUIDE[selected]
	for i in items.size():
		var b := items[i]
		b.visible = i < active_count
		if b.visible:
			b.position.y = (246 + 53 * i) if section == Page.HOME else (372 + 58 * i)
			b.accessibility_name = labels[i]
			b.set_meta("hint", hints[i])
			b.queue_redraw()


func focus_item(index: int) -> void:
	index = wrapi(index, 0, active_count)
	if selected == index:
		return
	tick(1.45)
	items[selected].queue_redraw()
	selected = index
	guide.text = GUIDE[selected]
	items[selected].queue_redraw()


func back() -> void:
	navigate(Page.HOME, [0, 0, 4, 5, 6][section])


func activate(index: int) -> void:
	focus_item(index)
	tick(.84)
	match section:
		Page.HOME:
			match index:
				0:
					navigate(Page.FIGHT)
				1:
					host.open_garage()
				2:
					host.open_editor()
				3:
					lobby.open_setup(true)
				4:
					navigate(Page.REPLAY)
				5:
					navigate(Page.SETTINGS)
				6:
					navigate(Page.EXIT)
		Page.FIGHT:
			match index:
				0:
					lobby.open_setup()
				1:
					lobby.open_duel()
				_:
					back()
		Page.SETTINGS:
			if index == 3:
				back()
				return
			var option: String = ["music", "sound", "motion"][index]
			settings.set_value("menu", option, not enabled_option(option))
			apply_settings()
			navigate(section, index)
			if settings.save(host.save_path + ".menu") != OK:
				description.text = "Не удалось записать настройки. Изменения действуют до выхода."
		Page.REPLAY:
			if index == active_count - 1:
				back()
			else:
				host.replay.play_last(index == 1)
		Page.EXIT:
			if index == 0:
				back()
			else:
				get_tree().quit()


func handle(key: Key) -> void:
	match key:
		KEY_UP, KEY_DOWN:
			focus_item(selected + (1 if key == KEY_DOWN else -1))
		KEY_ENTER, KEY_KP_ENTER:
			activate(selected)
		KEY_ESCAPE:
			if section != Page.HOME:
				back()
		KEY_SPACE, KEY_P:
			if section in [Page.HOME, Page.FIGHT]:
				if key == KEY_P:
					lobby.open_duel()
				else:
					lobby.open_setup()
		KEY_F, KEY_L:
			if section == Page.REPLAY and host.replay.last_match:
				activate(1 if key == KEY_L else 0)
		KEY_G, KEY_C, KEY_T, KEY_R, KEY_S:
			if section == Page.HOME:
				activate(1 + [KEY_G, KEY_C, KEY_T, KEY_R, KEY_S].find(key))


func draw_item(i: int) -> void:
	var b := items[i]
	var active := selected == i
	if active:
		b.draw_colored_polygon(
			PackedVector2Array([Vector2(11, 0), Vector2(401, 0), Vector2(390, 50), Vector2(0, 50)]),
			ORANGE
		)
		b.draw_line(Vector2(409, 2), Vector2(399, 48), ORANGE, 4, true)
	var color := COAL if active else PAPER
	b.draw_string(
		italic, Vector2(24, 35), b.accessibility_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, color
	)
	b.draw_string(
		display,
		Vector2(302, 31),
		b.get_meta("hint"),
		HORIZONTAL_ALIGNMENT_RIGHT,
		70,
		15,
		color if active else Color("#bcafa3")
	)


func wordmark(word: String, y: float, px: int, x: float) -> void:
	var width := display.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_set_transform_matrix(Transform2D(Vector2(349. / width, 0), Vector2(-.2, 1), Vector2(x, y)))
	draw_string(display, Vector2.ZERO, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _process(dt: float) -> void:
	if is_visible_in_tree():
		clock += dt
		queue_redraw()


func _draw() -> void:
	if background:
		draw_texture_rect(background, Rect2(0, 0, 1100, 680), false)
	wordmark("TASTE OF", 104, 82, 74)
	wordmark("METAL", 196, 116, 54)
	draw_colored_polygon(
		PackedVector2Array([Vector2(55, 207), Vector2(401, 207), Vector2(52, 220)]), ORANGE
	)
	if not motion:
		return
	# Independent arc bursts behind the fighter. No use of the combat RNG.
	for i in 58:
		var t := fposmod(clock + .045 * i, 2.61)
		if t > .86:
			continue
		var v := Vector2(260 * cos(i * 27.), -240 * abs(sin(i * 49.)))
		var p := Vector2(548, 437) + v * t + Vector2(0, 376 * t * t)
		draw_line(p, p + (v + Vector2(0, 752 * t)) * .018, Color(1, .54, .12, .99 - t), 2.0, true)
