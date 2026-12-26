extends "res://scripts/KitPreview.gd"

# A posing stand only. Combat continues to use ActiveRig and the installed chip.
var guard := true
var heavy := false
var hip_lift := 0.
var leg_segment := B.SEGMENT
var lightweight := false
var span := .319
var height := 1.02
var has_crest := false
var key := DirectionalLight3D.new()
var original := {}


func _ready() -> void:
	super()
	for light in viewport.get_children():
		if light is DirectionalLight3D:
			light.free()
	viewport.msaa_3d = Viewport.MSAA_4X
	camera.fov = 28
	camera.environment.background_color = Color("#b3a497")
	camera.environment.ambient_light_color = Color("#ffeada")
	camera.environment.ambient_light_energy = .47
	key.rotation_degrees = Vector3(-48, -32, 0)
	key.light_color = Color("#fff1da")
	key.light_energy = .9
	key.shadow_enabled = true
	key.shadow_opacity = .65
	key.directional_shadow_max_distance = 10
	key.shadow_bias = .035
	key.shadow_normal_bias = 1.2
	viewport.add_child(key)
	for setup in [[Vector3(-19, 51, 0), "#dddfff", .42], [Vector3(-32, 148, 0), "#ffe2cb", 1.24]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = setup[0]
		light.light_color = Color(setup[1])
		light.light_energy = setup[2]
		viewport.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 70)
	floor_mesh.mesh = plane
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://scripts/StudioFloor.gdshader")
	floor_mesh.material_override = surface
	viewport.add_child(floor_mesh)


func default_yaw() -> float:
	return .14 if heavy else .39


func reset_camera() -> void:
	yaw = default_yaw()
	zoom = .95 if has_crest else 1.
	height = 1.105 if has_crest else 1.02


func display(build_kit: Kit, red: bool) -> void:
	heavy = build_kit.weight_class(Kit.CORE) == 2
	hip_lift = build_kit.hip_lift()
	leg_segment = build_kit.leg_segment()
	lightweight = build_kit.weight_class(Kit.CORE) == 0
	span = build_kit.shoulder_span() if heavy or lightweight else .319
	has_crest = build_kit.models[Kit.HEAD] == 1
	reset_camera()
	guard = not (heavy or lightweight)
	original.clear()
	build(build_kit, red, -2)
	for link in model.get_children():
		original[link.name] = link.transform
	pose()


func pose() -> void:
	for link in model.get_children():
		link.transform = original[link.name]
	if not guard and not (heavy or lightweight):
		Skirt.preview(model)
		view()
		return
	var lowered := not guard
	var hip := Vector3(0, (1.085 if lowered else 1.016) + hip_lift, 0)
	var chest := Transform3D(Basis(Vector3.UP, -.21) * Basis(Vector3.BACK, -.135), hip + Vector3(.02, .39 * rise, 0))
	model.get_node("Pelvis").transform = Transform3D(Basis(Vector3.UP, -.16), hip)
	model.get_node("Torso").transform = chest
	model.get_node("Head").transform = Transform3D(
		Basis(Vector3.UP, .07) * Basis(Vector3.BACK, -.17), chest * Vector3(.034, .448 * rise, 0)
	)
	if lowered:
		chest = Transform3D(Basis.IDENTITY, hip + Vector3.UP * .39 * rise)
		model.get_node("Pelvis").transform = Transform3D(Basis.IDENTITY, hip)
		model.get_node("Torso").transform = chest
		model.get_node("Head").transform = Transform3D(Basis.IDENTITY, chest * Vector3(.034, .448 * rise, 0))
	var slim := model.has_node("Pelvis/Skirt") or lightweight
	for suffix in ["R", "L"]:
		var right: bool = suffix == "R"
		var side := 1. if right else -1.
		var shoulder := chest * Vector3(0, .18 * rise, side * span)
		var upper := Basis(Vector3.RIGHT, -.19 * side) * Basis(Vector3.BACK, .66 if right else .38)
		if lowered:
			upper = Basis(Vector3.RIGHT, (-.11 if lightweight else -.23) * side)
		var elbow := shoulder - upper.y * B.UPPER_ARM
		var lower := Basis(Vector3.RIGHT, .31 * -side) * Basis(Vector3.BACK, 2.94 if right else 2.12)
		if lowered:
			lower = Basis(Vector3.RIGHT, -.038 * side) * Basis(Vector3.BACK, .22 if lightweight else .055)
		model.get_node("Arm" + suffix).transform = Transform3D(upper, (shoulder + elbow) * .5)
		model.get_node("Fore" + suffix).transform = Transform3D(lower * Basis(Vector3.UP, (2.21 if lowered else .47) * side), elbow - lower.y * B.LOWER_ARM * .5)
		var joint := hip + Vector3(0, 0, side * B.HIP_SPAN)
		var ankle := Vector3(-.21 * side, B.ANKLE_Y, side * (.192 if slim else .298))
		if lightweight and lowered:
			ankle = Vector3(-.052 * side, B.ANKLE_Y, side * .19)
		if heavy:
			ankle = Vector3(-.018 * side, B.ANKLE_Y, side * .255) if lowered else Vector3(-.21 * side, B.ANKLE_Y, side * .251)
		var axis := ankle - joint
		var offset := sqrt(leg_segment * leg_segment - axis.length_squared() * .25)
		var bend := Vector3(1, 0, (.040 if slim else .38) * side).slide(axis.normalized()).normalized()
		if lowered:
			bend = Vector3(1., 0., .20 * side).slide(axis.normalized()).normalized()
		var knee := (joint + ankle) * .5 + bend * offset
		for bone in [["Thigh", joint, knee], ["Shin", knee, ankle]]:
			var direction: Vector3 = bone[1].direction_to(bone[2])
			var frame := Basis(Quaternion(Vector3.DOWN, direction))
			model.get_node(bone[0] + suffix).transform = Transform3D(frame, (bone[1] + bone[2]) * .5)
		model.get_node("Foot" + suffix).transform = Transform3D(
			Basis(Vector3.UP, -.35 if right else .08), ankle - Vector3.UP * B.ANKLE_Y / 2
		)
	Skirt.preview(model)
	view()


func view() -> void:
	turntable.rotation.y = yaw - PI / 2
	var focus := Vector3(0, height + (framing_rise - 1.) * .45, 0)
	camera.position = focus + Vector3(0, .13, 4.69 * (1. + (framing_rise - 1.) * .35) / zoom)
	camera.look_at(focus)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if event.double_click:
				reset_camera()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom + (.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -.2), .95 if has_crest else 1., 3.8)
	elif event is InputEventMouseMotion and dragging:
		yaw += event.relative.x * .012
		height = clampf(height + event.relative.y * .004 / zoom, .24, 1.86)
	else:
		return
	accept_event()
	view()
