extends RefCounted

const SURFACE = preload("res://ui/plate.gdshader")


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
		base.draw_texture_rect(
			load("res://ui/metal_plate_02.jpg"), rect, true, Color(1, 1, 1, alpha)
		)
