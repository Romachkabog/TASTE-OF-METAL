extends RefCounted

# Shared resources only. Each fighter gets its own nodes, slot tags and wear.
const GLOVE_WIDTH := .1715
# Blender exports the shared brush texture without the MixRGB multiplier.
const TINT := {"Ink": Color("#2f2836"), "Plum": Color("#644669"), "Plate": Color("#797980")}
const Skirt = preload("res://scripts/PhantomSkirt.gd")
static var model := preload("res://scripts/ArmourModel.gd").new(
	"res://art/phantom/phantom.glb", GLOVE_WIDTH, TINT
)


static func fit(parent: Node3D, link: String, slot: int, width := 1.) -> void:
	var skirt: Skirt
	if link == "Pelvis":
		skirt = Skirt.new()
		parent.add_child(skirt)
	model.fit(parent, link, slot, width, skirt)
	if link == "Head":
		var pink := Color("#ff38c7")
		model.glow(parent, slot, pink, Vector3(.162, .003, -.05), Vector2(.21, .16), "Glow")
		model.glow(parent, slot, pink, Vector3(.162, .003, .04), Vector2(.1302, .088), "GlowCluster")
