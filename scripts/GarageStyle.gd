extends "res://scripts/TacticsPanel.gd"

const ORANGE := Color("#e89143")
const PAPER := Color("#fff9ed")
const ASH := Color("#bcbab8")
const DARK := Color("#101012")
const TILE := Color("#252729")
const BORDER := Color("#414044")
var heading_font := FontVariation.new()


func prepare_style() -> void:
	heading_font.base_font = (
		ThemeDB.fallback_font
		if DisplayServer.get_name() == "headless"
		else load("res://ui/RussoOne-Regular.ttf")
	)
	heading_font.variation_transform = Transform2D(Vector2(.94, .16), Vector2(0, 1), Vector2.ZERO)
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), DARK)
	draw_rect(Rect2(0, 0, 1100, 78), Color("#19191c"))
	Steel.texture(self, Rect2(0, 0, 1100, 78), .22)
	Steel.texture(self, Rect2(0, 78, 1100, 602), .065)
	draw_line(Vector2(0, 78), Vector2(1100, 78), BORDER)
	draw_line(Vector2(25, 590), Vector2(1075, 590), BORDER)
	for i in 3:
		draw_line(Vector2(24 + i * 8, 54), Vector2(36 + i * 8, 24), ORANGE, 4, true)


func heading(value: String, rect: Rect2, px := 18, tint := PAPER) -> Label:
	var item := label(value, rect, px, tint)
	item.add_theme_font_override("font", heading_font)
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return item


func style_action(b: Button, active := false, primary := false) -> void:
	var fill := ORANGE if primary else (Color("#492a1a") if active else TILE)
	var ink := DARK if primary else (ORANGE if active else PAPER)
	paint(b, fill, ink)
	for state in ["normal", "hover", "pressed"]:
		var panel := box(
			fill if state == "normal" else fill.lightened(.11),
			ORANGE if active or state != "normal" else Color.TRANSPARENT,
			2
		)
		if state == "pressed":
			panel.content_margin_top = 2
		if active:
			panel.border_width_left = 4
		b.add_theme_stylebox_override(state, panel)
	b.add_theme_stylebox_override("disabled", box(Color("#1b1b1e"), Color.TRANSPARENT, 2))
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND


func action(value: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var b := button(value, rect, callback)
	style_action(b, false, primary)
	if primary:
		b.add_theme_font_override("font", heading_font)
		b.add_theme_font_size_override("font_size", 17)
	return b
