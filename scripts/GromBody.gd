extends RefCounted

const Apron = preload("res://scripts/GromApron.gd")
static var model := preload("res://scripts/ArmourModel.gd").new(
	"res://art/grom/grom.glb", .203, {"Argent": Color("#aab5c2")}
)


static func fit(parent: Node3D, link: String, slot: int, size := Vector3.ONE) -> void:
	var apron: Apron
	if link == "Pelvis":
		apron = Apron.new()
		parent.add_child(apron)
	model.fit(parent, link, slot, 1., apron, size)
	if link == "Head":
		for side in [-1, 1]:
			var at := Vector3(.145, .005, .048 * side)
			model.glow(parent, slot, Color("#278cff"), at * size, Vector2(.138, .046) * size.y, "Arc%d" % side)
