extends "res://scripts/TacticsPanel.gd"

# The same opaque screen covers preparation and emergency decisions.
# It takes no time from either player.
signal accepted
signal cancelled
var seat: Label
var heading: Label
var corner: Label
var instruction: Label
var proceed: Button
var back: Button
var tint := GOLD


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var heavy := FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 1.15
	var caption := label("ИГРОК", Rect2(154, 192, 226, 38), 22)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seat = label("", Rect2(148, 206, 230, 200), 144)
	seat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	corner = label("", Rect2(148, 406, 230, 36), 16, MUTED)
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("ЛОКАЛЬНЫЙ PvP    /    ПЕРЕДАЧА УПРАВЛЕНИЯ", Rect2(450, 184, 540, 32), 14, MUTED)
	heading = label("", Rect2(450, 224, 545, 52), 30)
	instruction = label("", Rect2(450, 289, 536, 74), 17)
	proceed = button("", Rect2(450, 388, 353, 54), accepted.emit)
	back = button("Назад   Esc", Rect2(819, 388, 148, 54), cancelled.emit)
	for control in [seat, heading, proceed]:
		control.add_theme_font_override("font", heavy)
	for btn in [proceed, back]:
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	hide()


func present(player: int, side: int, emergency: bool) -> void:
	tint = AMBER if side == 0 else RED
	seat.text = "0%d" % (player + 1)
	seat.add_theme_color_override("font_color", tint)
	corner.text = "ЛЕВЫЙ УГОЛ" if side == 0 else "ПРАВЫЙ УГОЛ"
	heading.text = "Перезапуск приводов" if emergency else "Закрытая подготовка"
	instruction.text = "Передайте компьютер игроку %d. Соперник отворачивается.\n" % (player + 1)
	instruction.text += (
		"После открытия у вас будет %d секунд на выбор." % int(B.EMERGENCY_SECONDS)
		if emergency
		else "Время на настройку не ограничено."
	)
	proceed.text = ("Выбрать привод" if emergency else "Открыть сборку") + "     /     Пробел"
	paint(proceed, tint, INK)
	back.visible = not emergency
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	show()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), Color("#111214"))
	for i in 12:
		var x := 740 + 51 * i
		draw_line(Vector2(x, 0), Vector2(x - 216, 680), Color("#1a1b1d"), 16)
	draw_style_box(box(Color("#232528"), Color("#4b4c4e"), 12), Rect2(90, 127, 920, 399))
	draw_line(Vector2(414, 173), Vector2(414, 480), Color("#4b4c4e"), 2)
	draw_line(Vector2(127, 128), Vector2(386, 128), tint, 5)
	for i in 3:
		draw_line(Vector2(126 + i * 11, 481), Vector2(135 + i * 11, 454), tint, 5, true)
