extends "res://scripts/KitPreview.gd"

# Unlit backdrop and typography live in the parent. Render only the selected
# robot into this transparent viewport, using the garage's actual fight meshes.
var hero := false
var time := 0.
var span := .32
var rest_yaw := -.53
var touched := false


func _ready() -> void:
	super()
	viewport.transparent_bg = true
	camera.environment.ambient_light_energy = .60
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, 161, 0)
	rim.light_color = Color("#ffc378")
	rim.light_energy = 2.
	if hero:
		rim.rotation_degrees = Vector3(-28, 143, 0)
		rim.light_color = Color("#ff9a45")
		rim.light_energy = 4.2
		camera.environment.ambient_light_energy = .42
		camera.environment.ambient_light_color = Color("#dbb69a")
	viewport.add_child(rim)
	set_process(hero)


func build_stand() -> void:
	# The menu supplies its own background.
	pass


func pose(kit: Kit, red: bool) -> void:
	time = 0.
	dragging = false
	touched = false
	rest_yaw = -.54 if hero else (-.65 if red else .65)
	yaw = rest_yaw
	span = kit.shoulder_span()
	build(kit, red, -2)
	guard(0.)
	view()


func guard(phase: float) -> void:
	var chest := model.get_node("Torso") as Node3D
	for side in ["L", "R"]:
		var left: bool = side == "L"
		var sign_z := -1. if left else 1.
		var shoulder := chest.position + Vector3(0, .18, sign_z * span)
		var upper := (
			Basis(Vector3.RIGHT, -.11 * sign_z)
			* Basis(Vector3.BACK, (.64 if left else .34) + .038 * phase)
		)
		var lower := (
			Basis(Vector3.RIGHT, -.24 * sign_z)
			* Basis(Vector3.BACK, (2.43 if left else 2.63) + .061 * phase)
		)
		var elbow := shoulder - upper.y * B.UPPER_ARM
		model.get_node("Arm" + side).transform = Transform3D(
			upper, shoulder - upper.y * B.UPPER_ARM * .5
		)
		model.get_node("Fore" + side).transform = Transform3D(
			lower, elbow - lower.y * B.LOWER_ARM * .5
		)


func view() -> void:
	turntable.rotation.y = yaw - PI / 2
	var height := 1.48 if hero else 1.54
	var target := Vector3(0, height, 0)
	camera.position = target + Vector3(0, -.18 if hero else .04, 2.86 if hero else 2.55)
	camera.look_at(target)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not model.get_child_count():
		return
	time += dt
	if not touched:
		yaw = rest_yaw + .105 * sin(.56 * time)
	guard(sin(time * 2.2))
	view()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if event.double_click:
			touched = false
			yaw = rest_yaw
	elif event is InputEventMouseMotion and dragging:
		touched = true
		yaw += event.relative.x * .012
	else:
		return
	accept_event()
	view()
