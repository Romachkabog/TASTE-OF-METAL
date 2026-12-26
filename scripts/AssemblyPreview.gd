extends "res://scripts/KitPreview.gd"

signal pointed(index: int)
signal picked(index: int)
signal projected

var inspect := -1
var arm_link := ""
var overview := true
var down := Vector2.ZERO
var moved := false
var meshes: Array[MeshInstance3D] = []
var bounds := {}
var saved_yaw: float
var saved_zoom: float


func _ready() -> void:
	super()
	resized.connect(func(): projected.emit())


func build(kit: Kit, red: bool, index: int) -> void:
	super(kit, red, index)
	meshes.clear()
	bounds.clear()
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var id: int = piece.get_meta("slot", -1)
		if id < 0:
			continue
		meshes.append(piece)
		var local := model.global_transform.affine_inverse() * piece.global_transform
		var box := local * piece.get_aabb()
		bounds[id] = box if not bounds.has(id) else bounds[id].merge(box)
	view()


func center(id: int) -> Vector3:
	return model.to_global(bounds[id].get_center())


func anchor(id: int) -> Vector2:
	return camera.unproject_position(center(id)) * size / Vector2(viewport.size)


func hit(at: Vector2) -> int:
	var pixel := at * Vector2(viewport.size) / size
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	var nearest := INF
	var id := -1
	for piece in meshes:
		var inv := piece.global_transform.affine_inverse()
		var contact: Variant = piece.get_aabb().intersects_ray(inv * origin, inv.basis * direction)
		if contact != null:
			var distance := origin.distance_squared_to(piece.to_global(contact))
			if distance < nearest:
				nearest = distance
				id = piece.get_meta("slot")
	return id


func illuminate(id: int) -> void:
	for piece in meshes:
		piece.material_overlay = overlay if piece.get_meta("slot") == id else null
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func focus_part(id: int, link := "") -> void:
	arm_link = link
	var start := camera.transform
	if inspect < 0:
		saved_yaw = yaw
		saved_zoom = zoom
	inspect = id
	dragging = false
	if id < 0:
		yaw = saved_yaw
		zoom = saved_zoom
	else:
		yaw = -.38 if id < 2 else (-.67 if id % 2 == 0 else .67)
		zoom = 1.
	view()
	if smooth_view:
		var goal := camera.transform
		camera.transform = start
		travel = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		travel.tween_method(fly.bind(start, goal), 0., 1., .32)


func fly(weight: float, start: Transform3D, goal: Transform3D) -> void:
	move_camera(weight, start, goal)
	projected.emit()


func view() -> void:
	super()
	if overview and inspect == -1:
		var focus := Vector3(0, 1.03 + (framing_rise - 1.) * .45, 0)
		camera.position = focus + Vector3(0, .47, 4.52 / zoom)
		camera.look_at(focus)
	if inspect >= 0 and bounds.has(inspect):
		var distance: float = [.94, 2.05, 1.94, 1.94, .94, .94, 2.26, 2.26, 1.27, 1.27][inspect]
		var target := center(inspect)
		if arm_link != "":
			var bone := model.get_node(arm_link + ("L" if inspect == Kit.ARM_L else "R")) as Node3D
			target = bone.global_position
			distance = 1.08
		if inspect == Kit.CORE:
			distance *= rise
		distance /= zoom
		target.x += .155 * distance
		camera.position = target + Vector3(0, .085, distance)
		camera.look_at(target)
	projected.emit()


func _gui_input(event: InputEvent) -> void:
	if not overview:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			down = event.position
			moved = false
			dragging = true
		elif dragging:
			dragging = false
			if not moved and inspect < 0:
				var id := hit(event.position)
				if id >= 0:
					picked.emit(id)
		accept_event()
		return
	if event is InputEventMouseMotion:
		if dragging:
			moved = moved or down.distance_to(event.position) > 4.
			if not moved:
				return
		elif inspect < 0:
			pointed.emit(hit(event.position))
			return
	super(event)
