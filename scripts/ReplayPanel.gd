extends "res://scripts/TacticsPanel.gd"

const Tape = preload("res://scripts/MatchTape.gd")
const View = preload("res://scripts/ReplayView.gd")
const Movie = preload("res://scripts/MovieExport.gd")
const SPEEDS := [.25, .5, 1., 2.]
const Lens = preload("res://scripts/FightCamera.gd")
var stage
var tape: Tape
var last_match: Tape
var from_home := false
var view: View
var film := TextureRect.new()
var file := FileDialog.new()
var movie: Movie
var analysis_button: Button
var analysis: Array[Label] = []
var bar: Control
var transport: Control
var timeline: HSlider
var play_button: Button
var speed_button: Button
var angle: Button
var elapsed: Label
var note: Label
var exit_button: Button
var round_pick: OptionButton
var speaker: Array[AudioStreamPlayer] = []
var next_sound := 0
var cursor := 0.
var clip := -1
var stopped := false
var speed := 2
var autoplay := -1.
var auto_button: Button
var result_row: Control
var notice: Label
var last_path := ""
var was_disabled := false
var export_mode := Lens.TV
var folder_button: Button


func setup(host) -> void:
	stage = host
	hide()
	size = Vector2(1100, 680)
	place(film, Rect2(0, 0, 1100, 680))
	film.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar = page()
	mount = bar
	var rail := Panel.new()
	rail.add_theme_stylebox_override("panel", box(Color("#111214f9"), Color("#4b4c4e"), 10))
	place(rail, Rect2(20, 572, 1060, 96))
	note = label("", Rect2(39, 576, 500, 32), 14, TEXT)
	round_pick = OptionButton.new()
	round_pick.fit_to_longest_item = false
	round_pick.focus_mode = Control.FOCUS_NONE
	round_pick.add_theme_font_size_override("font_size", 14)
	round_pick.tooltip_text = "Перейти к началу раунда"
	round_pick.item_selected.connect(go_round)
	paint(round_pick, INK, GOLD)
	place(round_pick, Rect2(543, 576, 139, 32))
	note.clip_text = true
	analysis_button = button("[A] Аналитика", Rect2(690, 576, 179, 32), toggle_analysis)
	analysis_button.focus_mode = Control.FOCUS_NONE
	for i in 2:
		var detail := label("", Rect2(20 + i * 830, 86, 230, 197), 15, AMBER if i == 0 else RED)
		detail.add_theme_stylebox_override("normal", box(Color("#111214f9"), Color("#4b4c4e")))
		analysis.append(detail)
	exit_button = button("", Rect2(888, 587, 172, 54), close)
	paint(exit_button, GOLD, INK)
	transport = Control.new()
	place(transport, Rect2(40, 611, 830, 44))
	mount = transport
	play_button = button("", Rect2(0, 0, 130, 40), toggle)
	speed_button = button("", Rect2(139, 0, 69, 40), change_speed)
	angle = button("", Rect2(217, 0, 182, 40), cycle)
	elapsed = label("", Rect2(695, 0, 143, 40), 14)
	elapsed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	angle.clip_text = true
	paint(play_button, Color("#55331d"), GOLD)
	timeline = HSlider.new()
	timeline.add_theme_stylebox_override("slider", box(Color("#47484a"), Color.TRANSPARENT, 2))
	timeline.add_theme_stylebox_override("grabber_area", box(GOLD, Color.TRANSPARENT, 2))
	place(timeline, Rect2(412, 0, 280, 40))
	timeline.step = 1.
	timeline.value_changed.connect(seek)
	for control in [exit_button, play_button, speed_button, angle, timeline]:
		control.focus_mode = Control.FOCUS_NONE
	mount = null
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		speaker.append(player)
	# Keep post-match actions on the card, separate from the setup hotkeys.
	result_row = Control.new()
	stage.scorecard.add_child(result_row)
	result_row.size = Vector2(580, 86)
	mount = result_row
	auto_button = button("Хайлайты", Rect2(0, 0, 190, 43), play.bind(true))
	button("[F] Весь бой", Rect2(197, 0, 177, 43), play.bind(false))
	var export_btn := button("[M] Сохранить MP4", Rect2(381, 0, 199, 43), pick_file)
	paint(export_btn, GOLD, INK)
	notice = label("", Rect2(0, 48, 580, 35), 14)
	notice.add_theme_stylebox_override("normal", box(Color("#111214f9")))
	notice.clip_text = true
	folder_button = button("Открыть папку", Rect2(424, 48, 156, 35), open_folder)
	mount = null
	file.access = FileDialog.ACCESS_FILESYSTEM
	file.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file.title = "Сохранить полный бой в MP4"
	file.filters = PackedStringArray(["*.mp4 ; Видео MP4"])
	file.about_to_popup.connect(style_dialog)
	file.file_selected.connect(save)
	add_child(file)
	set_process(false)


func style_dialog() -> void:
	var theme_for_export := Theme.new()
	var surface := box(Steel.base(), Steel.accent().darkened(.52))
	var highlight := box(Steel.highlight(), Steel.accent())
	var frame_style := surface.duplicate() as StyleBoxFlat
	frame_style.expand_margin_top = 30.
	frame_style.set_content_margin_all(8.)
	theme_for_export.set_stylebox("embedded_border", "Window", frame_style)
	theme_for_export.set_stylebox("panel", "AcceptDialog", surface)
	theme_for_export.set_stylebox("panel", "PopupMenu", surface)
	theme_for_export.set_stylebox("hover", "PopupMenu", highlight)
	theme_for_export.set_stylebox("panel", "Tree", surface)
	theme_for_export.set_stylebox("selected", "Tree", highlight)
	theme_for_export.set_stylebox("selected_focus", "Tree", highlight)
	for widget in ["Button", "LineEdit", "OptionButton"]:
		theme_for_export.set_stylebox("normal", widget, surface)
		theme_for_export.set_stylebox("focus", widget, box(Color.TRANSPARENT, Steel.accent()))
		if widget != "LineEdit":
			theme_for_export.set_stylebox("hover", widget, highlight)
			theme_for_export.set_stylebox("pressed", widget, highlight)
	file.theme = theme_for_export


func message(value: String, path := "") -> void:
	last_path = path
	notice.text = value
	notice.tooltip_text = path if path else value
	notice.visible = not value.is_empty()
	notice.size.x = 416 if path else 580
	folder_button.visible = not path.is_empty()


func open_folder() -> void:
	OS.shell_open(last_path.get_base_dir())


func clear() -> void:
	autoplay = -1.
	set_process(false)
	tape = null
	result_row.hide()


func offer(record: Tape) -> void:
	if record.board.size() < 2:
		return
	tape = record
	if stage.menu:
		last_match = record
	export_mode = stage.broadcast.mode
	result_row.position = Vector2(0, stage.scorecard.size.y + 9)
	result_row.show()
	message("")
	autoplay = 2.5
	set_process(true)


func cancel_auto() -> void:
	autoplay = -1.
	auto_button.text = "[L] Хайлайты"
	if not visible:
		set_process(false)


func pick_file() -> void:
	cancel_auto()
	if Movie.find_encoder().is_empty():
		message("Нужен FFmpeg в PATH. Инструкция по установке в README, раздел 9.16.")
		return
	var movies := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	file.current_dir = (
		movies
		if movies.is_absolute_path() and DirAccess.dir_exists_absolute(movies)
		else OS.get_user_data_dir()
	)
	file.title = "Сохранить бой в MP4   /   " + Lens.LABELS[export_mode]
	file.current_file = (
		"Taste Of Metal " + Time.get_datetime_string_from_system().replace(":", "-") + ".mp4"
	)
	file.popup_centered(Vector2i(850, 500))


func save(path: String) -> void:
	if path.get_extension().to_lower() != "mp4":
		path += ".mp4"
	movie = Movie.new()
	if not movie.begin(tape, path):
		message(movie.error)
		movie = null
		return
	play(false)
	RenderingServer.frame_post_draw.connect(capture_frame)


func capture_frame() -> void:
	if movie and movie.error.is_empty() and movie.frame < movie.total:
		movie.write(view.get_texture().get_image())


func play_last(best: bool) -> void:
	if not last_match or visible:
		return
	from_home = true
	tape = last_match
	play(best)
	exit_button.text = "[Esc] Повторы"


func play(best: bool) -> void:
	if visible or not tape:
		return
	cancel_auto()
	bar.show()
	round_pick.clear()
	for i in tape.rounds.size():
		round_pick.add_item("Раунд %d" % (i + 1))
	round_pick.visible = movie == null
	note.size.x = 815 if movie else 500
	analysis_button.visible = (
		not movie and tape.telemetry.size() == tape.board.size() * Tape.STRIDE * 2
	)
	set_analysis(false)
	stage.hud.hide()
	was_disabled = get_viewport().disable_3d
	get_viewport().disable_3d = true
	stage.get_tree().paused = true
	if stage.sounds:
		stage.sounds.reset()
		stage.gong.stop()
	view = View.new()
	add_child(view)
	view.build(stage, tape)
	film.texture = view.get_texture()
	clip = 0 if best else -1
	view.lens.mode = Lens.DIRECTOR if best else export_mode
	speed = 2
	stopped = false
	transport.visible = movie == null
	exit_button.text = (
		"[Esc] Отменить" if movie else ("[Esc] Пропустить" if best else "[Esc] Итоги")
	)
	timeline.max_value = tape.board.size() - 1
	show()
	set_process(true)
	seek(tape.clips[0].start if best else 0.)
	if movie:
		progress()


func close() -> void:
	if not visible:
		return
	if movie:
		RenderingServer.frame_post_draw.disconnect(capture_frame)
		if movie.complete:
			message("Видео сохранено  ·  " + movie.target.get_file(), movie.target)
		else:
			message(movie.error if movie.error else "Сохранение отменено")
		movie.cleanup()
		movie = null
	for player in speaker:
		player.stop()
		player.stream = null
	film.texture = null
	view.queue_free()
	view = null
	hide()
	stage.hud.show()
	get_viewport().disable_3d = was_disabled
	stage.get_tree().paused = from_home
	if from_home:
		from_home = false
		tape = null
	set_process(false)


func _exit_tree() -> void:
	if movie:
		movie.cleanup()
	if visible:
		get_viewport().disable_3d = was_disabled


func go_round(index: int) -> void:
	if not visible or movie or index < 0 or index >= tape.rounds.size():
		return
	clip = -1
	exit_button.text = return_label()
	seek(tape.rounds[index])


func return_label() -> String:
	if from_home:
		return "[Esc] Повторы"
	return "[Esc] К разбору" if stage.review_panel.visible else "[Esc] Итоги"


func seek(value: float) -> void:
	if clip >= 0 and (value < tape.clips[clip].start or value > tape.clips[clip].end):
		clip = -1
		exit_button.text = return_label()
	cursor = clampf(value, 0, tape.board.size() - 1)
	for player in speaker:
		player.stop()
	next_sound = 0
	while next_sound < tape.audio.size() and tape.audio[next_sound].at < cursor:
		next_sound += 1
	view.opening_shot = Lens.RINGSIDE if clip == 1 else Lens.TV
	view.draw_frame(cursor, 0., true)
	refresh()


func toggle() -> void:
	stopped = not stopped
	if not stopped:
		view.lens.orbit = false
		view.lens.dirty = true
		if cursor >= tape.board.size() - 1:
			seek(0)
	for player in speaker:
		player.stream_paused = stopped
	refresh()


func change_speed() -> void:
	speed = (speed + 1) % SPEEDS.size()
	refresh()


func cycle(step := 1) -> void:
	view.lens.cycle(step)
	if clip < 0:
		export_mode = view.lens.mode
	view.draw_frame(cursor, 0., false, stopped)
	refresh()


func stamp(value: float) -> String:
	var sec := int(value / Tape.FPS)
	return "%02d:%02d" % [sec / 60, sec % 60]


func set_analysis(active: bool) -> void:
	analysis_button.text = "[A] Кинорежим" if active else "[A] Аналитика"
	for detail in analysis:
		detail.visible = active


func toggle_analysis() -> void:
	if analysis_button.visible:
		bar.show()
		set_analysis(not analysis[0].visible)
		refresh()


func refresh() -> void:
	var round_id := int(tape.board[int(cursor)].x)
	if round_pick.selected != round_id and round_id < round_pick.item_count:
		round_pick.select(round_id)
	if analysis[0].visible:
		for i in 2:
			var offset := (int(cursor) * 2 + i) * Tape.STRIDE
			var data := tape.telemetry.slice(offset, offset + Tape.STRIDE)
			analysis[i].text = (
				"ПРОЧНОСТЬ   /   HP\nГолова   %d    Корпус   %d\nРуки Л / П     %d / %d\nНоги Л / П     %d / %d\n\nСтамина     %.1f%%\nНагрев ЦПУ     %.1f%%\nУрон за раунд   %d HP"
				% Array(data)
			)
	timeline.set_value_no_signal(cursor)
	elapsed.text = stamp(cursor) + "  /  " + stamp(tape.board.size() - 1)
	play_button.text = "Продолжить" if stopped else "Пауза"
	speed_button.text = "×" + str(SPEEDS[speed])
	angle.text = view.lens.title(tape.names)
	if clip >= 0:
		note.text = (
			"ХАЙЛАЙТЫ    %d / %d      •      %s"
			% [
				clip + 1,
				tape.clips.size(),
				tape.clips[clip].title if analysis[0].visible else "Эпизод"
			]
		)
		if slow() and not stopped:
			note.text += "      •      ЗАМЕДЛЕНИЕ"
	elif stopped:
		note.text = "Пауза    ПКМ · Вращать    Колесо · Масштаб    ← / → · 5 с"
	else:
		note.text = "Пробел · Пауза    Tab · Камера    ← / → · 5 с    H · Интерфейс"


func slow() -> bool:
	return clip >= 0 and cursor >= tape.clips[clip].at - 9 and cursor < tape.clips[clip].at + 24


func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_ESCAPE:
			close()
		elif movie:
			return
		elif key == KEY_SPACE:
			toggle()
		elif key in [KEY_TAB, KEY_C]:
			cycle(-1 if event.shift_pressed else 1)
		elif key == KEY_A:
			toggle_analysis()
		elif key == KEY_H:
			bar.visible = not bar.visible
		elif key in [KEY_LEFT, KEY_RIGHT]:
			seek(cursor + (300 if key == KEY_RIGHT else -300))
	elif stopped and not movie:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			view.lens.inspect(view.camera, event.relative, 0)
		elif (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			view.lens.inspect(
				view.camera,
				Vector2.ZERO,
				1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			)


func progress() -> void:
	note.text = (
		"ЭКСПОРТ MP4      •      Подготовка кадров   %d%%      •      %d / %d"
		% [100 * movie.frame / movie.total, movie.frame, movie.total]
	)
	if movie.frame >= movie.total:
		note.text = "ЭКСПОРТ MP4      •      Кодирование видео и звука…"


func _process(dt: float) -> void:
	if autoplay >= 0.:
		autoplay -= dt
		auto_button.text = "[L] Хайлайты  ·  %d" % ceili(autoplay)
		if autoplay <= 0.:
			play(true)
		return
	if movie:
		movie.poll()
		if movie.complete or movie.error:
			close()
			return
		progress()
		if movie.frame < movie.total:
			var sample := movie.frame * Movie.STEP
			if movie.frame == movie.total - 1:
				sample = tape.board.size() - 1
			view.draw_frame(sample, 1. / Movie.FPS)
		return
	if stopped:
		view.draw_frame(cursor, 0., false, true)
		refresh()
		return
	var rate: float = SPEEDS[speed] * (.35 if slow() else 1.)
	cursor += dt * Tape.FPS * rate
	if clip >= 0 and cursor > tape.clips[clip].end:
		clip += 1
		if clip == tape.clips.size():
			close()
		else:
			seek(tape.clips[clip].start)
		return
	if cursor >= tape.board.size() - 1:
		cursor = tape.board.size() - 1
		toggle()
		bar.show()
	view.draw_frame(cursor, dt * rate)
	while next_sound < tape.audio.size() and tape.audio[next_sound].at <= cursor:
		var cue := tape.audio[next_sound]
		var voice := speaker[next_sound % speaker.size()]
		voice.stream = cue.stream
		voice.volume_linear = cue.gain
		voice.pitch_scale = maxf(.25, cue.pitch * rate)
		voice.play()
		next_sound += 1
	refresh()
