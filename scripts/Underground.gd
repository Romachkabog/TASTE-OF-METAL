extends "res://scripts/TacticsPanel.gd"

const Portrait = preload("res://scripts/FighterPortrait.gd")
const Roster = preload("res://scripts/FreeFight.gd")
const PAPER := Color("#fff9ed")
const ORANGE := Color("#de792d")
const Site = Portrait.Room.Site
const GYM_PLATE = preload("res://ui/gym.gdshader")
const VERMILION := Color("#ff503b")
const CANVAS := Color("#f6e8cd")
const LEAGUE_PLATE = preload("res://ui/league.gdshader")
const ICE := Color("#62e6ff")
const SILVER := Color("#e1f4ff")
enum Page { HOME, FIGHT, REPLAY, SETTINGS, EXIT }
const SETTINGS_KEYS := ["music", "sound", "motion", "living_robots"]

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
	"Звук  /  Анимация меню  /  Живые роботы",
	"Выход с подтверждением"
]
var guide: Label
var version: Label
var heading: Label
var description: Label
var display: Font
var italic := FontVariation.new()
var items: Array[Button] = []
var plates: Array[ShaderMaterial] = []
var selected := 0
var section := Page.HOME
var active_count := 0
var current_site := 0
var dissolve := TextureRect.new()
var transition: Tween
var editor_transition: Tween
var site_label: Button
var site_buttons: Array[Button] = []
var site_plates: Array[ShaderMaterial] = []
var accent := ORANGE
var masthead := Control.new()
var music := AudioStreamPlayer.new()
var click := AudioStreamPlayer.new()
var settings := ConfigFile.new()
var motion := true


func build(parent, stage) -> void:
	lobby = parent
	host = stage
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	display = ThemeDB.fallback_font
	add_child(music)
	add_child(click)
	if DisplayServer.get_name() != "headless":
		display = load("res://ui/RussoOne-Regular.ttf")
		music.stream = load("res://audio/foundry.ogg")
		click.stream = load("res://audio/latch.ogg")
		music.volume_db = -14
		click.volume_db = -14
	italic.base_font = display
	italic.variation_transform = Transform2D(Vector2(.91, .18), Vector2(0, 1), Vector2.ZERO)
	settings.load(host.save_path + ".menu")
	hero.hero = true
	place(hero, Rect2(0, 0, 1100, 680))
	hero.animate = enabled_option("motion")
	current_site = Portrait.Room.saved_site(settings)
	hero.location(current_site)
	dissolve.mouse_filter = MOUSE_FILTER_IGNORE
	dissolve.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(dissolve, Rect2(0, 0, 1100, 680))
	for panel in [host.garage, host.editor]:
		panel.visibility_changed.connect(editor_changed.bind(panel))
	var veil := GradientTexture2D.new()
	veil.gradient = Gradient.new()
	veil.gradient.offsets = PackedFloat32Array([0, .36, .56, 1])
	veil.gradient.colors = PackedColorArray(
		[Color("#050506fa"), Color("#070606ed"), Color("#09060500"), Color("#09060500")]
	)
	veil.fill_to = Vector2.RIGHT
	var shadow := TextureRect.new()
	shadow.texture = veil
	shadow.mouse_filter = MOUSE_FILTER_IGNORE
	place(shadow, Rect2(0, 0, 1100, 680))
	masthead.mouse_filter = MOUSE_FILTER_IGNORE
	place(masthead, Rect2(0, 0, 450, 230))
	masthead.draw.connect(draw_title)
	var chrome := ShaderMaterial.new()
	chrome.shader = preload("res://ui/wordmark.gdshader")
	masthead.material = chrome
	for i in 3:
		var b := button(
			["‹", Portrait.Room.NAMES[current_site], "›"][i],
			Rect2([779, 825, 1001][i], 28, 172 if i == 1 else 42, 41),
			change_site.bind(-1 if i == 0 else 1)
		)
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.tooltip_text = "Сменить мастерскую  /  ← →"
		b.add_theme_font_override("font", display)
		b.add_theme_font_size_override("font_size", 17 if i == 1 else 29)
		var steel := mount_plate(b, 7 + i)
		site_buttons.append(b)
		site_plates.append(steel)
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.draw.connect(update_site_button.bind(b, steel))
		if i == 1:
			site_label = b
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
		plates.append(mount_plate(b, i))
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
	apply_site_style()
	apply_settings()
	navigate(Page.HOME)


# Fade the incoming editor while the 3D camera approaches the shoulder or CPU.
# The editor owns input immediately, including when a transition is interrupted.
func editor_changed(panel: Control) -> void:
	if not is_visible_in_tree() or not motion or DisplayServer.get_name() == "headless":
		return
	if editor_transition:
		editor_transition.kill()
	modulate.a = 1.
	panel.modulate.a = 1.
	hero.set_process(true)
	if not panel.visible:
		hero.frame_section(section)
		return
	hero.approach(panel == host.editor)
	panel.modulate.a = 0.
	editor_transition = create_tween()
	(
		editor_transition
		. tween_property(self, "modulate:a", 0., .20)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_IN)
	)
	editor_transition.tween_property(panel, "modulate:a", 1., .15)
	editor_transition.tween_callback(hero.set_process.bind(false))


func apply_site_style() -> void:
	Steel.select_site(current_site)
	var ink := PAPER
	var plate := Steel.SURFACE
	var muted := Color("#bfafa0")
	accent = ORANGE
	match current_site:
		Site.GYM:
			ink = CANVAS
			plate = GYM_PLATE
			accent = VERMILION
			muted = Color("#d7b6a4")
		Site.LAB:
			ink = SILVER
			plate = LEAGUE_PLATE
			accent = ICE
			muted = Color("#9cb7cb")
	masthead.material.set_shader_parameter("gym", current_site == Site.GYM)
	site_label.text = Portrait.Room.NAMES[current_site]
	for i in site_buttons.size():
		var b := site_buttons[i]
		b.add_theme_color_override("font_color", ink if b == site_label else accent)
		b.add_theme_color_override("font_hover_color", ink)
		b.add_theme_color_override("font_pressed_color", ink)
	for mat in plates + site_plates:
		mat.shader = plate
	for b in items + site_buttons:
		b.queue_redraw()
	for info in [nameplate, stats, guide, description]:
		info.add_theme_color_override("font_color", ink)
	heading.add_theme_color_override("font_color", accent)
	version.add_theme_color_override("font_color", muted)
	masthead.queue_redraw()


func change_site(direction: int) -> void:
	tick(.78)
	current_site = wrapi(current_site + direction, 0, Portrait.Room.NAMES.size())
	apply_site_style()
	if motion and DisplayServer.get_name() != "headless":
		# Keep a single frame during the dissolve, not two live 3D worlds.
		if transition:
			transition.kill()
		dissolve.texture = ImageTexture.create_from_image(hero.viewport.get_texture().get_image())
		dissolve.modulate.a = 1.
		transition = create_tween()
		transition.tween_property(dissolve, "modulate:a", 0., .32)
		transition.tween_callback(func(): dissolve.texture = null)
	hero.location(current_site)
	settings.set_value("menu", "location", current_site)
	if settings.save(host.save_path + ".menu") != OK:
		push_warning("Не удалось сохранить выбор мастерской")


func refresh(first: Loadout) -> void:
	hero.pose(first.kit, false, first.make_chip().stance.preferred())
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
	hero.animate = motion
	hero.set_process(motion)
	hero.frame_section(section)
	queue_redraw()
	sync_audio()


func tick(pitch: float) -> void:
	if click.stream and enabled_option("sound"):
		click.pitch_scale = pitch
		click.play()


func navigate(next: Page, index := 0) -> void:
	section = next
	hero.frame_section(section)
	heading.text = ["", "НА РИНГ", "ПОВТОРЫ", "НАСТРОЙКИ", "ВЫЙТИ ИЗ ИГРЫ?"][section]
	var labels := []
	var hints := []
	description.text = ""
	match section:
		Page.HOME:
			labels = [
				"НА РИНГ", "ГАРАЖ", "ЧИПЫ И МОДУЛИ", "ТРЕНИРОВКА", "ПОВТОРЫ", "НАСТРОЙКИ", "ВЫХОД"
			]
			hints = ["ПРОБЕЛ", "G", "C", "T", "R", "S", ""]
		Page.FIGHT:
			description.text = "Сразись с роботом из гаража или сыграй вдвоём за одним компьютером."
			labels = ["СВОБОДНЫЙ БОЙ", "ЛОКАЛЬНЫЙ PVP", "НАЗАД"]
			hints = ["ПРОБЕЛ", "P", "ESC"]
		Page.SETTINGS:
			description.text = "«Живые роботы» меняют движения и физику в следующем бою. Выключи для сравнения."
			labels = ["МУЗЫКА", "ЗВУКИ КНОПОК", "АНИМАЦИЯ МЕНЮ", "ЖИВЫЕ РОБОТЫ", "НАЗАД"]
			for option in SETTINGS_KEYS:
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
	version.visible = not guide.visible and section != Page.SETTINGS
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
			if index == SETTINGS_KEYS.size():
				back()
				return
			var option: String = SETTINGS_KEYS[index]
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
		KEY_LEFT, KEY_RIGHT:
			change_site(-1 if key == KEY_LEFT else 1)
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


func mount_plate(b: Button, index: int) -> ShaderMaterial:
	if b.material is ShaderMaterial:
		b.material.set_shader_parameter("menu_face", true)
	var plate := ColorRect.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.show_behind_parent = true
	var steel := Steel.surface(float(index))
	steel.set_shader_parameter("plate", true)
	steel.set_shader_parameter("size", b.size)
	plate.material = steel
	b.add_child(plate)
	plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	b.button_down.connect(b.queue_redraw)
	b.button_up.connect(b.queue_redraw)
	return steel


func update_site_button(b: Button, steel: ShaderMaterial) -> void:
	steel.set_shader_parameter("selected", b.is_hovered() or b.button_pressed)
	steel.set_shader_parameter("pressed", b.button_pressed)


func draw_item(i: int) -> void:
	var b := items[i]
	var active := selected == i
	var steel := plates[i]
	steel.set_shader_parameter("selected", active)
	steel.set_shader_parameter("pressed", b.button_pressed)
	var dy := 4 if b.button_pressed else 0
	var color := Color("#ffa955") if active else Color("#dddcd6")
	if current_site == Site.LAB:
		color = Color.WHITE if active else SILVER
	elif current_site == Site.GYM:
		color = Color.WHITE if active else CANVAS
	var pos := Vector2(32, 32 + dy)
	if current_site == Site.MILL:
		for x in [15, 386]:
			var pin := Vector2(x, 22 + dy)
			b.draw_circle(pin + Vector2.DOWN, 4, Color("#ffffff26"), true, -1, true)
			b.draw_circle(pin, 4, Color("#151416"), true, -1, true)
			b.draw_circle(pin, 3, Color("#565455"), true, -1, true)
			b.draw_arc(pin, 2.4, 3.4, 5.9, 10, Color("#888680"), 1, true)
			b.draw_line(pin - Vector2(2, 1), pin + Vector2(2, 1), Color("#151619"), 1.4, true)
	var shadow := Color("#090807")
	b.draw_string(
		italic,
		pos + Vector2.DOWN * 2,
		b.accessibility_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		25,
		shadow
	)
	b.draw_string(italic, pos, b.accessibility_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, color)
	var hint: String = b.get_meta("hint")
	if not hint.is_empty():
		var w := maxi(
			30, ceili(display.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 12
		)
		var key := Rect2(367 - w, 10 + dy, w, 25)
		var key_ink := ORANGE if active else PAPER
		if current_site == Site.LAB:
			key_ink = ICE if active else SILVER
			key.position.x = 373 - w
			b.draw_rect(key, Color("#051321d0"))
			b.draw_rect(key, ICE if active else Color("#60869a"), false, 1.)
		elif current_site == Site.GYM:
			key_ink = Color("#220e0a") if active else CANVAS
			key.position.x = 353. - w * .5
		else:
			b.draw_rect(Rect2(key.position + Vector2.DOWN, key.size), Color("#ffffff31"))
			b.draw_rect(key, Color("#131417dd"))
		b.draw_string(
			display,
			Vector2(key.position.x, 28 + dy),
			hint,
			HORIZONTAL_ALIGNMENT_CENTER,
			w,
			14,
			key_ink
		)


func wordmark(word: String, y: float, px: int, x: float) -> void:
	var width := display.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	masthead.draw_set_transform_matrix(
		Transform2D(Vector2(349. / width, 0), Vector2(-.2, 1), Vector2(x, y))
	)
	for i in range(6, 0, -1):
		masthead.draw_string(
			display,
			Vector2(1, i),
			word,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			px,
			Color("#23262a") if i > 3 else Color("#555755")
		)
	masthead.draw_string(display, Vector2.ZERO, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)
	masthead.draw_set_transform_matrix(Transform2D.IDENTITY)


func draw_title() -> void:
	wordmark("TASTE OF", 104, 82, 74)
	wordmark("METAL", 196, 116, 54)
	masthead.draw_colored_polygon(
		PackedVector2Array([Vector2(55, 207), Vector2(401, 207), Vector2(52, 220)]), accent
	)
