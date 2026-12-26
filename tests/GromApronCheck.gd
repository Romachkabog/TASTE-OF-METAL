extends SceneTree

const Studio = preload("res://scripts/RiveterStudio.gd")
const Skirt = preload("res://scripts/GromApron.gd")
const B = preload("res://scripts/BalanceConfig.gd")
var failed := false
var smallest_gap := INF
var vertices := {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


# Compare actual imported vertices, independently of the contact profile.
func support(link: Node3D, axis: Vector3) -> float:
	if not vertices.has(link):
		var points := PackedVector3Array()
		for piece: MeshInstance3D in link.find_children("*", "MeshInstance3D", true, false):
			var local := link.global_transform.affine_inverse() * piece.global_transform
			points.append_array(local * piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		check(not points.is_empty(), "Missing geometry on " + link.name)
		vertices[link] = points
	var furthest := -INF
	for vertex: Vector3 in vertices[link]:
		furthest = maxf(furthest, axis.dot(vertex))
	return furthest


func inspect(skirt: Skirt, left: Node3D, right: Node3D) -> void:
	for panel in skirt.hinges:
		var dir := Vector3.RIGHT if panel.name == "Front" else Vector3.LEFT
		var axis := (dir + Vector3.UP * tan(Skirt.FLARE)).normalized()
		var inner := -support(panel, -axis)
		for thigh: Node3D in [left, right]:
			var local := panel.global_transform.affine_inverse() * thigh.global_transform
			var outer := support(thigh, local.basis.transposed() * axis) + local.origin.dot(axis)
			smallest_gap = minf(smallest_gap, inner - outer)
			check(inner > outer, "%s intersects %s by %.2f mm" % [panel.name, thigh.name, 1000. * (outer - inner)])


func exercise(stand: Studio, kit_segment: float) -> void:
	vertices.clear()
	var pelvis := stand.model.get_node("Pelvis") as Node3D
	var skirt := pelvis.get_node("Skirt") as Skirt
	var left := stand.model.get_node("ThighL") as Node3D
	var right := stand.model.get_node("ThighR") as Node3D
	check(skirt.hinges.size() == 2 and not skirt.is_physics_processing(), "Invalid stand hinges")
	inspect(skirt, left, right)
	stand.guard = true
	stand.pose()
	inspect(skirt, left, right)
	stand.guard = false
	stand.pose()
	var dt := 1. / 120.
	var gravity := Vector3.DOWN * B.GRAVITY
	for frame in 61:
		for thigh: Node3D in [left, right]:
			var sign_z := -1. if thigh == left else 1.
			var pitch := lerpf(-.85, 1.25, frame / 60.) if thigh == left else lerpf(1.25, -.85, frame / 60.)
			var basis := Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, -sign_z * .36 * sin(frame * .1))
			var hip := Vector3(0., 0., sign_z * B.HIP_SPAN)
			thigh.transform = pelvis.transform * Transform3D(basis, hip - basis.y * kit_segment * .5)
		skirt.step(left, right, dt, gravity)
		inspect(skirt, left, right)
	var raised := skirt.angles[0]
	check(raised > .9, "High knee did not lift front plate")
	skirt.step(null, right, dt, gravity)
	check(skirt.angles[0] < raised and skirt.angles[0] > .8, "Missing inertia on release")
	for frame in 120:
		skirt.step(null, right, dt, gravity)
	check(skirt.angles[0] < .001, "Plate did not settle after leg loss")


func run() -> void:
	var stand := Studio.new()
	root.add_child(stand)
	var kit := RobotKit.new()
	kit.models.fill(5)
	for id in 6:
		kit.models[RobotKit.LEG_L] = id
		stand.display(kit, false)
		print("Testing leg ", id)
		exercise(stand, kit.leg_segment())
	print("Checked both guards in 63 poses per kit. Minimum gap %.2f mm" % (smallest_gap * 1000.))
	stand.free()
	quit(1 if failed else 0)
