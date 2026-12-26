extends RefCounted

const TINT := {"Crimson": Color("#bf2632"), "Indigo": Color("#39334d")}
const CYAN := Color("#22eaff")
static var model := preload("res://scripts/ArmourModel.gd").new(
	"res://art/igla/igla.glb", .1535, TINT
)


static func fit(parent: Node3D, link: String, slot: int, rise := 1.) -> void:
	model.fit(parent, link, slot, 1., null, Vector3(1., rise, 1.))
	if link == "Head":
		model.glow(parent, slot, CYAN, Vector3(.147, 0, 0), Vector2(.146, .146), "Eye")
	elif link == "Torso":
		model.glow(parent, slot, CYAN, Vector3(.245, .142 * rise, 0), Vector2(.22, .22), "Core")
