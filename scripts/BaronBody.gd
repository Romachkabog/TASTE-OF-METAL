extends RefCounted

static var model := preload("res://scripts/ArmourModel.gd").new("res://art/baron/baron.glb", .194, {"Iron": Color("#635e59")})


static func fit(parent: Node3D, link: String, slot: int, width := 1., size := Vector3.ONE) -> void:
	model.fit(parent, link, slot, width, null, size)
	if link == "Head":
		for sign_z in [-1, 1]:
			var at := Vector3(.107, .006, sign_z * .047)
			model.glow(parent, slot, Color("#ff8732"), at * size, Vector2(.103, .071) * size.y, "Ember%d" % sign_z)
