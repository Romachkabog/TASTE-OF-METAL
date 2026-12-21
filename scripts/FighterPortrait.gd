extends "res://scripts/KitPreview.gd"

var edge_light: DirectionalLight3D
var shot := Vector3(-1.04, 1.01, 5.24)
var destination := Vector3(-.93, .995, 5.08)
var pan := .0
var orbit := .0
var animate := true:
	set(value):
		animate = value
		if room and room.sparks:
			room.sparks.emitting = value
			room.sparks.visible = value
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
		viewport.transparent_bg = false
		rim.light_cull_mask = 1
		edge_light = rim
		rim.rotation_degrees = Vector3(-28, 143, 0)
		rim.light_color = Color("#ff9a45")
		rim.light_energy = 4.2
		camera.environment.ambient_light_energy = .42
		camera.environment.ambient_light_color = Color("#dbb69a")
	viewport.add_child(rim)
	set_process(hero)


func location(index: int) -> void:
	super(index)
	if room.sparks:
		room.sparks.emitting = animate
	edge_light.light_color = Room.ACCENTS[index]
	if animate:
		pan = orbit + .32
	view()


func frame_section(index: int) -> void:
	destination = [
		Vector3(-.93, .995, 5.08),
		Vector3(-.66, 1.39, 3.35),
		Vector3(-.93, 1.03, 4.78),
		Vector3(-.72, 1.38, 3.65),
		Vector3(-.89, 1.19, 4.25)
	][index]
	orbit = [.83, -.28, -.35, .14, .56][index]
	if not animate:
		shot = destination
		pan = orbit
		view()


func approach(chip: bool) -> void:
	destination = Vector3(-.25, 1.72, 2.29) if chip else Vector3(-.22, 1.18, 3.75)
	orbit = -.44 if chip else .08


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
	if hero:
		var target := Vector3(shot.x, shot.y, 0)
		camera.position = target + Vector3(pan, clampf((shot.z - 3.85) * .41, -.14, .42), shot.z)
		camera.look_at(target)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var height := 1.54
	var target := Vector3(0, height, 0)
	camera.position = target + Vector3(0, .04, 2.55)
	camera.look_at(target)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not model.get_child_count():
		return
	time += dt
	var blend := 1. - exp(-7.5 * dt)
	shot = shot.lerp(destination, blend)
	pan = lerpf(pan, orbit + .061 * sin(.45 * time), blend)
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
