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
const Move = preload("res://scripts/ShowMove.gd")
var gesture := Move.new()
var costume: Kit
var lead := "R"
var playing := -1
var rest := {}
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
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = CURSOR_ARROW
		viewport.gui_disable_input = true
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
		if costume:
			perform(0.)
		shot = destination
		pan = orbit
		view()


func approach(chip: bool) -> void:
	destination = Vector3(-.25, 1.72, 2.29) if chip else Vector3(-.22, 1.18, 3.75)
	orbit = -.44 if chip else .08


func pose(kit: Kit, red: bool, primary := "R") -> void:
	time = 0.
	dragging = false
	touched = false
	rest_yaw = -.54 if hero else (-.65 if red else .65)
	yaw = rest_yaw
	span = kit.shoulder_span()
	build(kit, red, -2)
	if hero:
		costume = kit
		lead = primary
		rest.clear()
		for bone in model.get_children():
			rest[bone.name] = bone.transform
		gesture.stop()
		playing = -1
	guard(0.)
	view()


func perform(at: float) -> void:
	var start := Move.INTRO + 2.2
	var cycle := fposmod(at, start + Move.WIN + 3.4)
	var victory := cycle >= start
	playing = Move.COUNT + costume.celebration if victory else costume.greeting
	var progress := (cycle - start) / Move.WIN if victory else (cycle - .55) / Move.INTRO
	gesture.pose(costume, lead, playing, progress, true)
	var w := gesture.weight
	var pivot: Vector3 = rest.Pelvis.origin
	var offset := Vector3(0, -gesture.sink, gesture.shift)
	var rotation := Basis(Vector3.UP, gesture.twist * w) * Basis(Vector3.BACK, gesture.chest * w)
	for key in ["Torso", "Head"]:
		var bind: Transform3D = rest[key]
		var position3 := pivot + offset + rotation * (bind.origin - pivot)
		var orientation := rotation * bind.basis
		if key == "Head":
			orientation *= Basis(Vector3.BACK, gesture.nod * w)
		model.get_node(key).transform = Transform3D(orientation, position3)
	model.get_node("Pelvis").position = pivot + offset
	# Split the dip at the knees. Both feet stay on the platform.
	for side in ["L", "R"]:
		var knee := Vector3(gesture.sink * .72, offset.y * .5, offset.z * .5)
		for segment in ["Thigh", "Shin"]:
			var key: String = segment + side
			var bind: Transform3D = rest[key]
			var upper: bool = segment == "Thigh"
			var bend := gesture.sink * (1.55 if upper else -1.55)
			var delta := (knee + (offset if upper else Vector3.ZERO)) * .5
			model.get_node(key).transform = Transform3D(
				Basis(Vector3.BACK, bend) * bind.basis, bind.origin + delta
			)
	guard(sin(at * 2.2))


func guard(phase: float) -> void:
	var chest := model.get_node("Torso") as Node3D
	for side in ["L", "R"]:
		var left: bool = side == "L"
		var sign_z := -1. if left else 1.
		var shoulder := chest.position + Vector3(0, .18 * rise, sign_z * span)
		var upper := (
			Basis(Vector3.RIGHT, -.11 * sign_z)
			* Basis(Vector3.BACK, (.64 if left else .34) + .038 * phase)
		)
		var lower := (
			Basis(Vector3.RIGHT, -.24 * sign_z)
			* Basis(Vector3.BACK, (2.43 if left else 2.63) + .061 * phase)
		)
		if hero and gesture.weight > 0.:
			var aim := gesture.front if side == gesture.primary else gesture.rear
			var turn := Basis(Vector3.UP, gesture.twist * gesture.weight)
			shoulder = chest.position + turn * Vector3(0, .18 * rise, sign_z * span)
			var arm_plane := turn * Basis(Vector3.UP, sign_z * aim.z)
			upper = upper.slerp(arm_plane * Basis(Vector3.BACK, aim.x), gesture.weight)
			lower = lower.slerp(arm_plane * Basis(Vector3.BACK, aim.y), gesture.weight)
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
		var lift := gesture.weight if playing >= Move.COUNT or playing == Move.SALUTE else 0.
		var target := Vector3(shot.x, shot.y + lift * .24 + (framing_rise - 1.) * .52, 0)
		camera.position = (
			target + Vector3(pan, clampf((shot.z - 3.85) * .41, -.14, .42), shot.z + lift * .45)
		)
		camera.look_at(target)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var height := 1.54 + (framing_rise - 1.) * .55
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
	yaw = rest_yaw + .105 * sin(.56 * time)
	perform(time)
	view()


func _gui_input(event: InputEvent) -> void:
	if hero:
		return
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
