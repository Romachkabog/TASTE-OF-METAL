extends Control

const Steel = preload("res://scripts/SteelUI.gd")
const Program = preload("res://scripts/ChipProgram.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const INK := Color("#101113")
const TEXT := Color("#ecf1ee")
const MUTED := Color("#b9b9b6")
const MINT := Color("#6de9cd")
const AMBER := Color("#ffa832")
const GOLD := Color("#ff9847")
const RED := Color("#ff7968")

const Loadout = preload("res://scripts/ChipLoadout.gd")
var mount: Control
var module_panel


func _enter_tree() -> void:
	Steel.style_ink(self)
	if not visibility_changed.is_connected(queue_redraw):
		visibility_changed.connect(queue_redraw)


func add_modules(callback: Callable) -> void:
	module_panel = load("res://scripts/ModulePanel.gd").new()
	add_child(module_panel)
	module_panel.applied.connect(callback)


func module_button(rect: Rect2, callback: Callable) -> Button:
	var btn := button("Модули", rect, callback)
	var gear := preload("res://scripts/GearBadge.gd").new()
	gear.display(Loadout.Rack.SPRING)
	place(gear, Rect2(rect.position.x + 9, rect.position.y + (rect.size.y - 26) * .5, 26, 26))
	btn.text = "     Модули"
	return btn


func box(fill: Color, rim := Color.TRANSPARENT, radius := 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(mini(radius, 3))
	style.border_color = rim
	style.set_border_width_all(1)
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style


func place(node: Control, rect: Rect2) -> void:
	if mount:
		mount.add_child(node)
	else:
		add_child(node)
	node.position = rect.position
	node.size = rect.size
	if node is Button or node is Panel:
		Steel.finish(node)
	elif (
		node is Label or node is LineEdit or node is Range or node is ColorRect or node is ItemList
	):
		Steel.style_ink(node)
		if node is SpinBox:
			Steel.style_ink(node.get_line_edit())
	if node is OptionButton or node is MenuButton:
		var list: PopupMenu = node.get_popup()
		list.about_to_popup.connect(style_popup.bind(list))
		list.add_theme_constant_override("v_separation", 7)


# PopupMenu is a separate Window. Refresh it on demand, even for cached editors.
func style_popup(list: PopupMenu) -> void:
	list.add_theme_stylebox_override("panel", box(Steel.base(), Steel.accent().darkened(.5), 2))
	list.add_theme_stylebox_override("hover", box(Steel.highlight(), Steel.accent(), 2))
	list.add_theme_color_override("font_hover_color", Color.WHITE)


func label(title: String, rect: Rect2, font_size := 15, color := TEXT) -> Label:
	var item := Label.new()
	item.text = title
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", font_size)
	place(item, rect)
	return item


func paint(btn: Button, fill: Color, text_color: Color) -> void:
	btn.add_theme_stylebox_override("normal", box(fill))
	btn.add_theme_stylebox_override("hover", box(fill.lightened(.1), text_color.darkened(.4)))
	var pressed := box(fill.lightened(.06), GOLD)
	pressed.content_margin_top = 2
	pressed.content_margin_bottom = 0
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 2))
	btn.add_theme_stylebox_override("disabled", box(Color("#1b1b1e")))
	btn.add_theme_color_override("font_disabled_color", Color("#878788"))
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)


func button(title: String, rect: Rect2, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.add_theme_font_size_override("font_size", 15)
	paint(btn, Color("#292b2e"), TEXT)
	if callback.is_valid():
		btn.pressed.connect(callback)
	place(btn, rect)
	return btn


func page() -> Control:
	var root := Control.new()
	root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return root


func frame() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), INK)
	Steel.texture(self, Rect2(0, 0, 1100, 680), .08)
	draw_rect(Rect2(0, 0, 1100, 86), Color("#1b1c1e"))
	Steel.texture(self, Rect2(0, 0, 1100, 86), .24)
	for y in [86, 584]:
		draw_line(Vector2(24, y), Vector2(1076, y), Color("#4c4a49"))
	draw_rect(Rect2(53, 84, 108, 3), GOLD)
