extends RefCounted

const TINT := {"Ochre": Color("#936f51"), "Olive": Color("#5e5c3a")}
static var model := preload("res://scripts/ArmourModel.gd").new(
	"res://art/klepka/klepka.glb", .149, TINT
)


static func fit(parent: Node3D, link: String, slot: int, rise := 1.) -> void:
	model.fit(parent, link, slot, 1., null, Vector3(1., rise, 1.))
	if link == "Head":
		for side in [-1, 1]:
			var at := Vector3(.13, -.008, side * .057)
			model.glow(parent, slot, Color("#ffb542"), at, Vector2(.135, .13), "Lamp%d" % side)
