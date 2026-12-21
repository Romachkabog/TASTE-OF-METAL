extends RefCounted

const SURFACE = preload("res://ui/plate.gdshader")

static var ink: ShaderMaterial
static var site := 0
const Site = preload("res://scripts/Workshop.gd").Site


static func select_site(id: int) -> void:
	site = id
	RenderingServer.global_shader_parameter_set("workshop_style", id)


static func base() -> Color:
	return [Color("#101113"), Color("#1c1513"), Color("#071623")][site]


static func highlight() -> Color:
	return [Color("#543420"), Color("#851c10"), Color("#104461")][site]


static func accent() -> Color:
	return [Color("#ff9847"), Color("#ff9677"), Color("#60e5ff")][site]


static func style_ink(item: CanvasItem) -> void:
	if item.material or DisplayServer.get_name() == "headless":
		return
	if not ink:
		ink = ShaderMaterial.new()
		ink.shader = preload("res://ui/ink.gdshader")
	item.material = ink


static func surface(index: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("seed", index)
	if DisplayServer.get_name() != "headless":
		mat.set_shader_parameter("steel", load("res://ui/metal_plate_02.jpg"))
		mat.set_shader_parameter("oxide", load("res://ui/rusty_metal_05.jpg"))
	return mat


static func finish(control: Control) -> void:
	if control.material or DisplayServer.get_name() == "headless":
		return
	var mat := surface(float(control.get_index()))
	control.material = mat
	mat.set_shader_parameter("size", control.size)
	control.resized.connect(func(): mat.set_shader_parameter("size", control.size))
	if control is BaseButton:
		control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		control.button_down.connect(mat.set_shader_parameter.bind("pressed", true))
		control.button_up.connect(mat.set_shader_parameter.bind("pressed", false))
	else:
		mat.set_shader_parameter("panel", true)


static func texture(base: CanvasItem, rect: Rect2, alpha: float) -> void:
	if DisplayServer.get_name() != "headless":
		if site == Site.LAB:
			base.draw_rect(rect, Color("#06233b", alpha * .95))
			if rect.size.y <= 90:
				for x in range(0, 1100, 12):
					base.draw_line(
						Vector2(x, rect.end.y), Vector2(x + 36, rect.position.y), Color("#43cfff14")
					)
				base.draw_line(
					rect.position + Vector2(0, rect.size.y), rect.end, Color("#51dfff"), 2.
				)
			return
		if site == Site.GYM and rect.size.y <= 90:
			base.draw_rect(rect, Color("#780d08", .32))
			base.draw_line(rect.position + Vector2(0, rect.size.y), rect.end, Color("#dc3725"), 3.)
		base.draw_texture_rect(
			load("res://ui/metal_plate_02.jpg"), rect, true, Color(1, 1, 1, alpha)
		)
